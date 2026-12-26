import CoreKit
import Foundation
import Observation
import os

/// The lazily loaded file tree of one project, rendered as a flat array of visible rows.
///
/// Only folders that were listed ("loaded") are ever listed again; listing never recurses. Collapsing keeps a
/// folder's children, so expanding it again does not list it again. Reloads keep the expansion and loaded children
/// of subfolders that still exist; removed subfolders drop their state.
@MainActor
@Observable
final class FileTreeViewModel {
    /// The visible rows, recomputed only when expansion or loaded children change.
    private(set) var rows: [FileTreeRow] = []
    private(set) var showHiddenFiles: Bool
    private(set) var respectGitignore: Bool
    /// Whether `.gitignore` filtering can apply: a repository root and an ignore checker are known.
    private(set) var isGitignoreAvailable = false
    /// Whether the root folder has been listed at least once.
    private(set) var isRootLoaded = false
    /// The row the last `reveal(_:)` made visible, for the view to scroll to.
    private(set) var revealRequest: TreeRevealRequest?

    let root: URL
    /// Hidden files or .gitignore option changed: the workspace rebuilds Quick Open and repeats Find in Files.
    @ObservationIgnored var onOptionsChange: (@MainActor () -> Void)?
    /// After the rows are recomputed: the selection drops rows that vanished (TREEMULTI-A).
    @ObservationIgnored var onRowsRebuilt: (@MainActor () -> Void)?
    @ObservationIgnored let rootKey: DirectoryKey
    /// The listed folders and the expanded ones; changed only by this type and its extensions (`+Expansion`).
    @ObservationIgnored var loaded: [DirectoryKey: LoadedDirectory] = [:]
    @ObservationIgnored var expanded: Set<DirectoryKey> = [] {
        didSet { publishOpenFolders() }
    }

    @ObservationIgnored var openFolderWatch = OpenFolderWatch() // The direct watch (`+OpenFolders`).
    /// The remembered expansion (`+Expansion`): restored once, then written whenever it changes.
    @ObservationIgnored var expansionMemory = TreeExpansionMemory()
    /// Incremented per listing of a folder; only the newest listing's result is applied.
    @ObservationIgnored private var generations: [DirectoryKey: Int] = [:]
    /// Folders whose newest listing has not finished (first listings included). An option or repository change
    /// lists them again, so a result read with the old option or filtered with the old context is never applied.
    @ObservationIgnored private(set) var inFlight: [DirectoryKey: URL] = [:]
    /// Superseded listings waiting for their folder's newest listing to settle.
    @ObservationIgnored private let waiters = FolderListingWaiters()
    @ObservationIgnored private(set) var repository: TreeRepositoryContext?
    @ObservationIgnored private let lister: any DirectoryListing
    @ObservationIgnored let store: any SettingsStore
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger

    init(
        root: URL,
        lister: any DirectoryListing,
        store: any SettingsStore,
        errors: WorkspaceErrorReporter,
        logger: Logger
    ) {
        self.root = root
        rootKey = DirectoryKey(root)
        self.lister = lister
        self.store = store
        self.errors = errors
        self.logger = logger
        showHiddenFiles = store.value(for: AppSettings.showHiddenFiles)
        respectGitignore = store.value(for: AppSettings.respectGitignore)
    }

    /// Lists the project root, then expands the folders remembered from the last run (once).
    func loadRoot() async {
        await reload(root)
        await restoreExpansion()
    }

    func isExpanded(_ url: URL) -> Bool {
        expanded.contains(DirectoryKey(url))
    }

    /// Expands a collapsed folder (listing it the first time) or collapses an expanded one.
    func toggleExpansion(of node: FileNode) async {
        guard node.isExpandable else { return }
        let key = DirectoryKey(node.url)
        if expanded.contains(key) {
            expanded.remove(key)
            rebuildRows()
            return
        }
        expanded.insert(key)
        if loaded[key] == nil {
            await reload(node.url)
        }
        rebuildRows()
    }

    /// "Show hidden files": persisted, then every loaded or in-flight folder is listed again (expansion kept).
    func setShowHiddenFiles(_ value: Bool) async {
        guard value != showHiddenFiles else { return }
        showHiddenFiles = value
        store.set(value, for: AppSettings.showHiddenFiles)
        onOptionsChange?()
        await reloadKnownFolders()
    }

    /// "Respect .gitignore": persisted, then every loaded or in-flight folder is listed again (expansion kept).
    func setRespectGitignore(_ value: Bool) async {
        guard value != respectGitignore else { return }
        respectGitignore = value
        store.set(value, for: AppSettings.respectGitignore)
        onOptionsChange?()
        await reloadKnownFolders()
    }

    /// The repository context arrived or changed (`nil`: not a repository, or git unavailable). When filtering is
    /// on, the loaded and in-flight folders are listed and filtered again.
    func setRepository(_ context: TreeRepositoryContext?) async {
        guard context?.root != repository?.root else { return }
        repository = context
        isGitignoreAvailable = context != nil
        if respectGitignore {
            await reloadKnownFolders()
        }
    }

    /// Lists again only the event's folders (on rescan: all) that are loaded or being listed for the first time. A
    /// folder the direct watch is listing just now is listed once more by it, and not waited for.
    func handle(_ event: FileChangeEvent) async {
        if event.requiresRescan {
            await reloadKnownFolders()
            return
        }
        await reload(event.directories.compactMap { url in
            let key = DirectoryKey(url)
            return openFolderWatch.repeatIfRunning(key) ? nil : loaded[key]?.url ?? inFlight[key]
        })
    }

    /// Makes `url` visible right after a create or rename, without waiting for the file system event: expands every
    /// folder between the root and `url`, lists the ones not loaded yet, lists `url`'s parent again and asks the view
    /// to scroll it into view (`revealRequest`). Does nothing for a URL outside the root.
    func reveal(_ url: URL) async {
        let target = DirectoryKey(url)
        guard target.isDescendant(of: rootKey) else { return }
        var ancestors: [URL] = []
        var folder = url.deletingLastPathComponent()
        while DirectoryKey(folder).isDescendant(of: rootKey) {
            ancestors.insert(folder, at: 0)
            folder = folder.deletingLastPathComponent()
        }
        let parentKey = DirectoryKey(url.deletingLastPathComponent())
        for ancestor in [root] + ancestors {
            let key = DirectoryKey(ancestor)
            if key != rootKey {
                expanded.insert(key)
            }
            if loaded[key] == nil || key == parentKey {
                await reload(ancestor)
            }
        }
        rebuildRows()
        revealRequest = TreeRevealRequest(url: url)
    }

    // MARK: Listing

    /// Lists again every loaded folder and every folder whose listing is in flight; the newer listing wins.
    private func reloadKnownFolders() async {
        var folders = loaded.mapValues(\.url)
        folders.merge(inFlight) { loadedURL, _ in loadedURL }
        await reload(Array(folders.values))
    }

    func reload(_ urls: [URL]) async {
        await withTaskGroup(of: Void.self) { group in
            for url in urls {
                group.addTask { await self.reload(url) }
            }
        }
    }

    /// Lists `directory`. A listing superseded by a newer one of the same folder returns only once the newest one has
    /// settled, so a caller (e.g. an option toggle) never returns before the tree shows a listing made after its call.
    private func reload(_ directory: URL) async {
        let key = DirectoryKey(directory)
        let generation = (generations[key] ?? 0) + 1
        generations[key] = generation
        inFlight[key] = directory
        await list(directory, key: key, generation: generation)
        if generations[key] == generation {
            inFlight[key] = nil
            waiters.resumeAll(for: key)
        } else if inFlight[key] != nil {
            await waiters.wait(for: key)
        }
    }

    /// Applies the listing (or reports its failure) only if it is still the folder's newest one.
    private func list(_ directory: URL, key: DirectoryKey, generation: Int) async {
        let started = ContinuousClock.now
        let options = ListingOptions(includeHidden: showHiddenFiles)
        do throws(FileSystemError) {
            let listed = try await lister.children(of: directory, options: options)
            let children = await filtered(listed)
            guard generations[key] == generation, isWanted(key) else { return }
            apply(LoadedDirectory(url: directory, children: children), for: key)
            let elapsed = (ContinuousClock.now - started).inMilliseconds
            logger.debug("Tree folder reloaded in \(elapsed, format: .fixed(precision: 1), privacy: .public) ms")
        } catch {
            guard generations[key] == generation else { return }
            listingFailed(key, error: error)
        }
    }

    private func listingFailed(_ key: DirectoryKey, error: FileSystemError) {
        if key != rootKey {
            dropState(of: key, includingItself: true)
            rebuildRows()
        }
        if case .notFound = error, key != rootKey {
            // Deleted or renamed: no error for the user. The parent's own event removes the row.
            logger.info("Tree folder disappeared before it could be listed again")
            return
        }
        logger.error("Tree listing failed: \(key.path, privacy: .private)")
        errors.report(error)
    }

    /// Drops the entries the repository's ignore rules exclude, when the toggle is on and a repository is known.
    private func filtered(_ nodes: [FileNode]) async -> [FileNode] {
        guard respectGitignore, let repository, !nodes.isEmpty else { return nodes }
        do {
            let ignored = try await repository.ignoreChecker.ignoredPaths(
                nodes.map(\.url), repositoryRoot: repository.root
            )
            return ignored.isEmpty ? nodes : nodes.filter { !ignored.contains($0.url) }
        } catch {
            logger.error("Ignore check failed; showing the folder unfiltered")
            errors.report(error)
            return nodes
        }
    }

    /// The root, a folder still loaded, or a folder being expanded; a folder dropped meanwhile stays dropped.
    private func isWanted(_ key: DirectoryKey) -> Bool {
        key == rootKey || loaded[key] != nil || expanded.contains(key)
    }

    private func apply(_ directory: LoadedDirectory, for key: DirectoryKey) {
        let remaining = Set(directory.children.filter(\.isExpandable).map { DirectoryKey($0.url) })
        let removed = (loaded[key]?.children ?? [])
            .filter(\.isExpandable)
            .map { DirectoryKey($0.url) }
            .filter { !remaining.contains($0) }
        for subfolder in removed {
            dropState(of: subfolder, includingItself: true)
        }
        loaded[key] = directory
        if key == rootKey {
            isRootLoaded = true
        }
        rebuildRows()
    }

    /// Forgets the loaded children and expansion of every folder inside `key` (and of `key` itself if asked).
    private func dropState(of key: DirectoryKey, includingItself: Bool) {
        let isDropped = { (candidate: DirectoryKey) in
            candidate.isDescendant(of: key) || (includingItself && candidate == key)
        }
        for candidate in Array(loaded.keys) where isDropped(candidate) {
            loaded.removeValue(forKey: candidate)
        }
        expanded = expanded.filter { !isDropped($0) }
    }

    // MARK: Rows

    /// Recomputes the flat visible rows: depth-first over loaded children of expanded folders, in lister order.
    func rebuildRows() {
        var result: [FileTreeRow] = []
        appendRows(of: rootKey, depth: 0, into: &result)
        if result != rows { // Equal rows (a file written in an open folder) update no view.
            rows = result
        }
        persistExpansion()
        publishOpenFolders() // Also when unchanged: a folder deleted and created again is watched again.
        onRowsRebuilt?()
    }

    private func appendRows(of key: DirectoryKey, depth: Int, into result: inout [FileTreeRow]) {
        guard let children = loaded[key]?.children else { return }
        for node in children {
            let childKey = node.isExpandable ? DirectoryKey(node.url) : nil
            let isExpanded = childKey.map { expanded.contains($0) } ?? false
            result.append(FileTreeRow(node: node, depth: depth, isExpanded: isExpanded))
            if isExpanded, let childKey {
                appendRows(of: childKey, depth: depth + 1, into: &result)
            }
        }
    }
}
