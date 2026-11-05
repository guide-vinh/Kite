import CoreKit
import Foundation
@testable import Kite
import Observation
import Testing

/// An option toggle whose own listing is superseded by a newer listing of the same folder (e.g. from a watcher event)
/// returns only once that newer listing has settled. Ordering comes from gated fakes only: no sleeps, no timeouts.
/// Tree: `/project` holds folders `a` and `b`, hidden file `.hidden` and file `c.txt`; `a` holds `a1.txt`.
@MainActor
struct FileTreeOptionRaceTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let lister = GatedDirectoryLister()
    private let store = FakeSettingsStore()
    private let errors = WorkspaceErrorReporter()
    private var folderA: URL {
        root.appending(path: "a", directoryHint: .isDirectory)
    }

    private var folderB: URL {
        root.appending(path: "b", directoryHint: .isDirectory)
    }

    private var rootChildren: [FileNode] {
        [
            FileNodeFactory.folder("a", in: root), FileNodeFactory.folder("b", in: root),
            FileNodeFactory.file(".hidden", in: root, hidden: true), FileNodeFactory.file("c.txt", in: root),
        ]
    }

    /// The root is listed (and `a` expanded, if asked) before gating starts, with `checker` as the repository's.
    private func makeTree(checker: GatedIgnoreChecker?, expandA: Bool = false) async throws -> FileTreeViewModel {
        await lister.setChildren(rootChildren, of: root)
        await lister.setChildren([FileNodeFactory.file("a1.txt", in: folderA)], of: folderA)
        let tree = FileTreeViewModel(
            root: root, lister: lister, store: store, errors: errors, logger: WorkspaceFixture.logger
        )
        if let checker {
            await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        }
        await tree.loadRoot()
        if expandA {
            try await tree.toggleExpansion(of: #require(tree.rows.first { $0.node.name == "a" }).node)
        }
        await lister.startGating()
        await checker?.startGating()
        return tree
    }

    private func names(_ tree: FileTreeViewModel) -> [String] {
        tree.rows.map { String(repeating: "-", count: $0.depth) + $0.node.name }
    }

    private func event(_ folder: URL) -> FileChangeEvent {
        FileChangeEvent(directories: [folder], gitMetadataChanged: false, requiresRescan: false)
    }

    /// Takes the next `count` gated listings and keys them by path.
    private func nextListings(_ count: Int) async -> [String: GatedDirectoryLister.Call] {
        var byPath: [String: GatedDirectoryLister.Call] = [:]
        for _ in 0 ..< count {
            let call = await lister.nextStarted()
            byPath[call.path] = call
        }
        return byPath
    }

    // MARK: The toggle waits for the newer listing

    @Test func respectGitignoreReturnsOnlyAfterTheNewerListingIsApplied() async throws {
        store.set(false, for: AppSettings.respectGitignore)
        let checker = GatedIgnoreChecker(ignored: [folderB])
        let tree = try await makeTree(checker: checker)
        let probe = ReturnProbe()
        let toggle = Task {
            await tree.setRespectGitignore(true)
            probe.markReturned(names: tree.rows.map(\.node.name))
        }
        await expectTheToggleWaitsForTheNewerListing(tree, checker: checker, probe: probe)
        await toggle.value
        #expect(probe.namesAtReturn == ["a", "c.txt"], "returned before the filtered listing was applied")
        #expect(names(tree) == ["a", "c.txt"])
    }

    @Test func showHiddenFilesReturnsOnlyAfterTheNewerListingIsApplied() async throws {
        let checker = GatedIgnoreChecker()
        let tree = try await makeTree(checker: checker)
        let probe = ReturnProbe()
        let toggle = Task {
            await tree.setShowHiddenFiles(true)
            probe.markReturned(names: tree.rows.map(\.node.name))
        }
        await expectTheToggleWaitsForTheNewerListing(tree, checker: checker, probe: probe)
        await toggle.value
        #expect(probe.namesAtReturn == ["a", "b", ".hidden", "c.txt"], "returned before the new listing was applied")
        #expect(names(tree) == ["a", "b", ".hidden", "c.txt"])
    }

    /// The toggle's root listing is held; a watcher event starts a newer one, also held. The toggle's listing (and its
    /// ignore check) finishes first and is discarded; then the newer listing reaches its ignore check and is held
    /// there, before it is applied. At that point the toggle must not have returned. Releases everything at the end.
    private func expectTheToggleWaitsForTheNewerListing(
        _ tree: FileTreeViewModel,
        checker: GatedIgnoreChecker,
        probe: ReturnProbe
    ) async {
        let toggleListing = await lister.nextStarted()
        let watcher = Task { await tree.handle(event(root)) }
        let newerListing = await lister.nextStarted()
        #expect(toggleListing.path == "/project" && newerListing.path == "/project")
        await lister.release(toggleListing)
        await checker.release(checker.nextStarted())
        await lister.release(newerListing)
        let newerCheck = await checker.nextStarted()
        #expect(!probe.hasReturned, "the toggle returned while the newer listing was still in flight")
        await checker.release(newerCheck)
        await watcher.value
    }

    // MARK: Every waiter is resumed

    @Test func newerListingThatFailsDoesNotLeaveTheToggleWaiting() async throws {
        let tree = try await makeTree(checker: nil, expandA: true)
        let toggle = Task { await tree.setShowHiddenFiles(true) }
        let toggleListings = await nextListings(2)
        let watcher = Task { await tree.handle(event(folderA)) }
        let newerListing = await lister.nextStarted()
        for call in toggleListings.values {
            await lister.release(call)
        }
        await lister.release(newerListing, failing: .permissionDenied(folderA))
        await toggle.value
        await watcher.value
        #expect(errors.message == FileSystemError.permissionDenied(folderA).errorDescription)
        #expect(!tree.isExpanded(folderA))
        #expect(names(tree) == ["a", "b", ".hidden", "c.txt"])
    }

    @Test func newerListingOfADroppedFolderDoesNotLeaveTheToggleWaiting() async throws {
        let tree = try await makeTree(checker: nil, expandA: true)
        let toggle = Task { await tree.setShowHiddenFiles(true) }
        let toggleListings = await nextListings(2)
        let watcher = Task { await tree.handle(event(folderA)) }
        let newerListing = await lister.nextStarted()
        try await lister.release(#require(toggleListings["/project/a"]))
        await lister.setChildren(rootChildren.filter { $0.name != "a" }, of: root)
        let (rowChanges, rowChangeSink) = AsyncStream<Void>.makeStream()
        withObservationTracking { _ = tree.rows } onChange: { rowChangeSink.yield() }
        try await lister.release(#require(toggleListings["/project"]))
        var changes = rowChanges.makeAsyncIterator()
        _ = await changes.next()
        #expect(!tree.isExpanded(folderA), "the root's new listing dropped `a` before its newer listing finished")
        await lister.release(newerListing)
        await toggle.value
        await watcher.value
        #expect(names(tree) == ["b", ".hidden", "c.txt"])
    }

    @Test func cancelledToggleStopsWaitingForTheNewerListing() async throws {
        store.set(false, for: AppSettings.respectGitignore)
        let checker = GatedIgnoreChecker(ignored: [folderB])
        let tree = try await makeTree(checker: checker)
        let toggle = Task { await tree.setRespectGitignore(true) }
        let toggleListing = await lister.nextStarted()
        let watcher = Task { await tree.handle(event(root)) }
        let newerListing = await lister.nextStarted()
        toggle.cancel()
        await lister.release(toggleListing)
        await checker.release(checker.nextStarted())
        await toggle.value
        await lister.release(newerListing)
        await checker.release(checker.nextStarted())
        await watcher.value
        #expect(names(tree) == ["a", "c.txt"])
    }
}
