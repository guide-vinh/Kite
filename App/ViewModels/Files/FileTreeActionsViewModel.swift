import CoreKit
import Foundation
import Observation
import os

/// The file actions of one workspace: builds the context menus, holds the pending name sheet (New File…, New
/// Folder…, Rename…) and the pending Move to Trash confirmation, and performs the actions.
///
/// Nothing is moved to the Trash without `confirmTrash(_:)` (called only by the confirmation dialog's destructive
/// button). After a create or rename the tree lists the parent at once and the new item becomes the selection; a
/// trashed selection (or a selection inside a trashed folder) is cleared. Every failure goes to the error banner.
@MainActor
@Observable
final class FileTreeActionsViewModel {
    /// The name sheet being shown, if any.
    private(set) var namePrompt: FileNamePrompt?
    /// The Move to Trash waiting for confirmation, if any.
    private(set) var pendingTrash: TrashRequest?

    /// Selects a URL in the workspace (set by `WorkspaceViewModel`, which owns the selection).
    @ObservationIgnored var onSelect: (@MainActor (URL?) -> Void)? {
        didSet {
            drops.onSelect = onSelect
            selection.onSelect = onSelect
        }
    }

    /// Files dropped on the tree.
    let drops: FileTreeDropViewModel
    /// Space and the row menu's Quick Look (TREEQL).
    let quickLook: FileTreeQuickLookViewModel
    /// The tree's several-row selection (TREEMULTI-A).
    let selection: FileTreeSelectionViewModel
    /// The workspace's current selection (set by `WorkspaceViewModel`).
    @ObservationIgnored var currentSelection: (@MainActor () -> URL?)? {
        didSet { selection.currentSelection = currentSelection }
    }

    /// An item was renamed from the first URL to the second (set by `WorkspaceViewModel`: every editor tab at or
    /// under it follows, keeping its buffer).
    @ObservationIgnored var onItemRenamed: (@MainActor (URL, URL) -> Void)?
    /// Asked after the Trash confirmation, before the item is moved: Save / Don't Save / Cancel when it is or contains
    /// files open with unsaved changes. `false` cancels the trash (set by `WorkspaceViewModel`).
    @ObservationIgnored var confirmTrashingItem: (@MainActor (URL) async -> Bool)?
    /// An item was moved to the Trash (set by `WorkspaceViewModel`: editor tabs at or under it show "deleted on disk"
    /// and keep their text).
    @ObservationIgnored var onItemTrashed: (@MainActor (URL) async -> Void)?

    /// The tree window's undo manager (set by `FileTreeView`): Edit > Undo Rename while the tree has focus.
    @ObservationIgnored weak var undoManager: UndoManager?

    @ObservationIgnored let projectRoot: URL
    @ObservationIgnored let tree: FileTreeViewModel
    @ObservationIgnored private let terminal: TerminalTabsViewModel
    @ObservationIgnored let services: FileActionServices
    @ObservationIgnored let errors: WorkspaceErrorReporter
    @ObservationIgnored let logger: Logger
    @ObservationIgnored private var isPerforming = false

    init(
        projectRoot: URL,
        tree: FileTreeViewModel,
        terminal: TerminalTabsViewModel,
        services: FileActionServices,
        quickLook presenter: any QuickLookPresenting,
        errors: WorkspaceErrorReporter,
        logger: Logger
    ) {
        self.projectRoot = projectRoot
        self.tree = tree
        self.terminal = terminal
        self.services = services
        self.errors = errors
        self.logger = logger
        drops = FileTreeDropViewModel(
            root: projectRoot, tree: tree, importer: services.importer, errors: errors, logger: logger
        )
        quickLook = FileTreeQuickLookViewModel(presenter: presenter, tree: tree)
        selection = FileTreeSelectionViewModel(tree: tree)
        quickLook.currentSelection = { [weak self] in self?.currentSelection?() }
        quickLook.onSelect = { [weak self] url in self?.onSelect?(url) }
        quickLook.isRenaming = { [weak self] in self?.namePrompt != nil }
    }

    // MARK: Menus

    /// The menu of `target`. `canPaste` `nil` reads the clipboard for a tree menu being opened (a Changes row has no
    /// Paste); a tree row's accessibility actions pass `false`, so drawing a row never reads the clipboard (they offer
    /// no Paste; ⌘V still works).
    func menu(for target: FileContextTarget, canPaste: Bool? = nil) -> FileContextMenu {
        let isChange = if case .change = target {
            true
        } else {
            false
        }
        return FileContextMenu(
            target: target,
            projectRoot: projectRoot,
            canOpenTerminal: terminal.canCreateTab,
            canPaste: canPaste ?? (!isChange && hasFilesToPaste)
        )
    }

    /// The tree's menu target for a right-click: the clicked row, the selected rows when the clicked row is one of
    /// several selected (`urls`, from `List`), or the empty area (project root).
    func treeTarget(for urls: Set<URL>) -> FileContextTarget {
        let nodes = tree.rows.map(\.node).filter { urls.contains($0.url) }
        guard let node = nodes.first else {
            return .treeBackground
        }
        return nodes.count == 1 ? .treeItem(node) : .treeItems(nodes)
    }

    /// The Changes row's menu target: its absolute URL is the repository root + its repository-relative path.
    func changeTarget(for row: GitChangeRow, repositoryRoot: URL) -> FileContextTarget {
        let url = repositoryRoot.appending(path: row.path, directoryHint: .notDirectory)
        return .change(url: url, exists: !row.isMissingFromWorktree)
    }

    /// Runs `action` from `menu`; a disabled action does nothing.
    func perform(_ action: FileContextAction, from menu: FileContextMenu) {
        guard menu.isEnabled(action) else { return }
        switch action {
        case .newFile, .newFolder:
            guard let folder = menu.creationFolder else { return }
            namePrompt = FileNamePrompt(kind: action == .newFile ? .newFile : .newFolder, folder: folder)
        case .rename:
            beginRename(menu.itemURL)
        case .moveToTrash:
            requestTrash(menu.itemURLs)
        case .revealInFinder:
            services.revealer.reveal(menu.itemURL)
        case .openWithDefaultApp:
            menu.itemURLs.forEach(open)
        case .quickLook:
            quickLook.show(menu.itemURL)
        case .openTerminalHere:
            terminal.newTab(workingDirectory: menu.terminalDirectory)
        case .copy:
            services.pasteboard.write(fileURLs: menu.itemURLs)
        case .paste:
            guard let folder = menu.creationFolder else { return }
            paste(into: folder)
        case .duplicate:
            duplicate(menu.itemURL)
        case .copyPath:
            services.pasteboard.write(menu.itemURLs.map(ProjectRelativePath.absoluteText(of:)).joined(separator: "\n"))
        case .copyRelativePath:
            guard let relativePath = menu.relativePath else { return }
            services.pasteboard.write(relativePath)
        }
    }

    // MARK: Editor tab menu (same adapters as the file menus)

    func revealInFinder(_ url: URL) {
        services.revealer.reveal(url)
    }

    func copyPath(of url: URL) {
        services.pasteboard.write(ProjectRelativePath.absoluteText(of: url))
    }

    /// Writes `url`'s path relative to the project root; nothing for a file outside it.
    func copyRelativePath(of url: URL) {
        guard let relativePath = ProjectRelativePath.text(of: url, root: projectRoot) else { return }
        services.pasteboard.write(relativePath)
    }

    // MARK: Keyboard (selection)

    /// Whether a tree row is selected (Rename and Move to Trash by keyboard act on it).
    var hasSelection: Bool {
        currentSelection?() != nil
    }

    /// Return in the tree: renames the selected row.
    func renameSelection() {
        guard let selection = currentSelection?(), node(at: selection) != nil else { return }
        beginRename(selection)
    }

    /// ⌘⌫ in the tree: asks to move the selected rows to the Trash (one confirmation for all).
    func trashSelection() {
        requestTrash(selection.selectedURLs.filter { node(at: $0) != nil })
    }

    // MARK: Name sheet

    func updatePromptText(_ text: String) {
        namePrompt?.text = text
        namePrompt?.showsValidation = true
    }

    func cancelPrompt() {
        namePrompt = nil
    }

    /// Creates or renames with the typed name. An invalid name keeps the sheet open with its message and never
    /// reaches the service; a service failure closes the sheet and shows the banner.
    func confirmPrompt() async {
        guard var prompt = namePrompt, !isPerforming else { return }
        guard prompt.isValid else {
            prompt.showsValidation = true
            namePrompt = prompt
            return
        }
        isPerforming = true
        defer { isPerforming = false }
        do throws(FileSystemError) {
            let url = try await run(prompt)
            if case let .rename(item, _) = prompt.kind {
                onItemRenamed?(item, url) // Before selecting: the open tabs must not look left behind.
                registerRenameUndo(url, back: item)
            }
            if namePrompt?.id == prompt.id {
                namePrompt = nil
            }
            await tree.reveal(url)
            onSelect?(url)
        } catch {
            logger.error("File operation from the name sheet failed")
            if namePrompt?.id == prompt.id {
                namePrompt = nil
            }
            errors.report(error)
        }
    }

    // MARK: Trash

    /// Asks once to move `items` to the Trash; the project root is never one of them.
    func requestTrash(_ items: [URL]) {
        let rootKey = DirectoryKey(projectRoot)
        let request = TrashRequest(items: items.filter { DirectoryKey($0) != rootKey })
        guard !request.items.isEmpty else { return }
        pendingTrash = request
    }

    func cancelTrash() {
        pendingTrash = nil
    }

    /// The user confirmed `request` in the dialog: moves its items to the Trash, as one Undo step
    /// (`FileTreeActionsViewModel+Trash`).
    func confirmTrash(_ request: TrashRequest) async {
        if pendingTrash?.id == request.id {
            pendingTrash = nil
        }
        await trash(request.items)
    }

    // MARK: Private

    private func run(_ prompt: FileNamePrompt) async throws(FileSystemError) -> URL {
        let operations = services.fileOperations
        switch prompt.kind {
        case .newFile:
            return try await operations.createFile(named: prompt.text, in: prompt.folder, root: projectRoot)
        case .newFolder:
            return try await operations.createFolder(named: prompt.text, in: prompt.folder, root: projectRoot)
        case let .rename(item, _):
            return try await operations.rename(item, to: prompt.text, root: projectRoot)
        }
    }

    private func beginRename(_ item: URL) {
        guard DirectoryKey(item) != DirectoryKey(projectRoot) else { return }
        let isFolder = node(at: item)?.isDirectory ?? item.hasDirectoryPath
        namePrompt = FileNamePrompt(
            kind: .rename(item: item, isFolder: isFolder),
            folder: item.deletingLastPathComponent(),
            text: item.lastPathComponent
        )
    }

    private func open(_ url: URL) {
        guard services.opener.open(url) else {
            logger.error("No app could open the item")
            errors.report(FileActionError.openFailed(path: url.path(percentEncoded: false)))
            return
        }
    }

    func clearSelection(ifInside item: URL) {
        guard let selection = currentSelection?() else { return }
        let itemKey = DirectoryKey(item)
        let selectionKey = DirectoryKey(selection)
        if selectionKey == itemKey || selectionKey.isDescendant(of: itemKey) {
            onSelect?(nil)
        }
    }

    func node(at url: URL) -> FileNode? {
        let key = DirectoryKey(url)
        return tree.rows.first { DirectoryKey($0.node.url) == key }?.node
    }
}
