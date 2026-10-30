import CoreKit
import Foundation
@testable import Kite
import Testing

/// Tree: `/project` holds folders `a` and `b` and file `c.txt`; `a` holds `a1.txt` and folder `a2`; `a2` holds `x`.
@MainActor
struct FileTreeViewModelTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let lister = FakeDirectoryLister()
    private let store = FakeSettingsStore()
    private let errors = WorkspaceErrorReporter()
    private var folderA: URL {
        root.appending(path: "a", directoryHint: .isDirectory)
    }

    private var folderA2: URL {
        folderA.appending(path: "a2", directoryHint: .isDirectory)
    }

    private var folderB: URL {
        root.appending(path: "b", directoryHint: .isDirectory)
    }

    private func makeTree() async -> FileTreeViewModel {
        await lister.setChildren([
            FileNodeFactory.folder("a", in: root),
            FileNodeFactory.folder("b", in: root),
            FileNodeFactory.file(".hidden", in: root, hidden: true),
            FileNodeFactory.file("c.txt", in: root),
        ], of: root)
        await lister.setChildren([
            FileNodeFactory.file("a1.txt", in: folderA),
            FileNodeFactory.folder("a2", in: folderA),
        ], of: folderA)
        await lister.setChildren([FileNodeFactory.file("x", in: folderA2)], of: folderA2)
        return FileTreeViewModel(
            root: root,
            lister: lister,
            store: store,
            errors: errors,
            logger: WorkspaceFixture.logger
        )
    }

    private func names(_ tree: FileTreeViewModel) -> [String] {
        tree.rows.map { String(repeating: "-", count: $0.depth) + $0.node.name }
    }

    private func node(_ name: String, in tree: FileTreeViewModel) throws -> FileNode {
        try #require(tree.rows.first { $0.node.name == name }).node
    }

    @Test func rootLoadsOnOpenInListerOrder() async {
        let tree = await makeTree()
        await tree.loadRoot()
        #expect(names(tree) == ["a", "b", "c.txt"])
        #expect(await lister.calls == [.init(path: "/project", options: ListingOptions(includeHidden: false))])
        #expect(tree.isRootLoaded)
    }

    @Test func expandingListsTheFolderOnceAndCollapseKeepsIt() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", "c.txt"])
        #expect(tree.rows.first?.isExpanded == true)
        try await tree.toggleExpansion(of: node("a", in: tree))
        #expect(names(tree) == ["a", "b", "c.txt"])
        try await tree.toggleExpansion(of: node("a", in: tree))
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", "c.txt"])
        #expect(await lister.listCount(of: folderA) == 1)
        #expect(await lister.listCount(of: folderB) == 0)
    }

    @Test func hiddenToggleReloadsOnlyLoadedFoldersAndKeepsExpansion() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        await lister.clearLog()
        await tree.setShowHiddenFiles(true)
        let calls = await lister.calls
        #expect(Set(calls.map(\.path)) == ["/project", "/project/a"])
        #expect(calls.count == 2)
        let everyListingIncludesHidden = calls.allSatisfy(\.options.includeHidden)
        #expect(everyListingIncludesHidden)
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", ".hidden", "c.txt"])
        #expect(store.value(for: AppSettings.showHiddenFiles))
    }

    @Test func ignoredPathsFromTheCheckerAreDropped() async {
        let tree = await makeTree()
        let checker = FakeIgnoreChecker(ignored: [folderB])
        await tree.loadRoot()
        #expect(!tree.isGitignoreAvailable)
        await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        #expect(tree.isGitignoreAvailable)
        #expect(names(tree) == ["a", "c.txt"])
        #expect(await checker.callCount == 1)
        await tree.setRespectGitignore(false)
        #expect(names(tree) == ["a", "b", "c.txt"])
        #expect(await checker.callCount == 1)
        #expect(store.value(for: AppSettings.respectGitignore) == false)
    }

    @Test func eventForOneLoadedFolderListsOnlyThatFolder() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        await lister.clearLog()
        await tree.handle(FileChangeEvent(directories: [folderA], gitMetadataChanged: false, requiresRescan: false))
        #expect(await lister.listedPaths == ["/project/a"])
    }

    @Test func eventForAFolderThatIsNotLoadedListsNothing() async {
        let tree = await makeTree()
        await tree.loadRoot()
        await lister.clearLog()
        await tree.handle(FileChangeEvent(
            directories: [folderB, folderA],
            gitMetadataChanged: false,
            requiresRescan: false
        ))
        #expect(await lister.listedPaths.isEmpty)
    }

    @Test func eventURLWithTrailingSlashMatchesFolderWithout() async throws {
        await lister.setChildren([FileNodeFactory.folder("a", in: root, trailingSlash: false)], of: root)
        let tree = FileTreeViewModel(
            root: root,
            lister: lister,
            store: store,
            errors: errors,
            logger: WorkspaceFixture.logger
        )
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        #expect(try !node("a", in: tree).url.hasDirectoryPath)
        await lister.clearLog()
        let slashed = URL(filePath: "/project/a/", directoryHint: .isDirectory)
        await tree.handle(FileChangeEvent(directories: [slashed], gitMetadataChanged: false, requiresRescan: false))
        #expect(await lister.listedPaths == ["/project/a"])
    }

    @Test func rescanListsEveryLoadedFolderOnceAndKeepsExpansion() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        await lister.clearLog()
        await tree.handle(FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true))
        let listed = await lister.listedPaths
        #expect(listed.sorted() == ["/project", "/project/a"])
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", "c.txt"])
    }

    @Test func removedSubfolderDropsItsState() async throws {
        let tree = await makeTree()
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("a", in: tree))
        try await tree.toggleExpansion(of: node("a2", in: tree))
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "--x", "b", "c.txt"])
        await lister.setChildren([FileNodeFactory.file("a1.txt", in: folderA)], of: folderA)
        await tree.handle(FileChangeEvent(directories: [folderA], gitMetadataChanged: false, requiresRescan: false))
        #expect(names(tree) == ["a", "-a1.txt", "b", "c.txt"])
        #expect(!tree.isExpanded(folderA2))
        await lister.setChildren([
            FileNodeFactory.file("a1.txt", in: folderA),
            FileNodeFactory.folder("a2", in: folderA),
        ], of: folderA)
        await tree.handle(FileChangeEvent(directories: [folderA], gitMetadataChanged: false, requiresRescan: false))
        #expect(names(tree) == ["a", "-a1.txt", "-a2", "b", "c.txt"])
        try await tree.toggleExpansion(of: node("a2", in: tree))
        #expect(await lister.listCount(of: folderA2) == 2)
    }

    @Test func listingErrorGoesToTheBannerAndTheFolderStaysCollapsed() async throws {
        let tree = await makeTree()
        await lister.setFailure(.permissionDenied(folderB), for: folderB)
        await tree.loadRoot()
        try await tree.toggleExpansion(of: node("b", in: tree))
        #expect(errors.message == FileSystemError.permissionDenied(folderB).errorDescription)
        #expect(!tree.isExpanded(folderB))
        #expect(names(tree) == ["a", "b", "c.txt"])
    }

    // MARK: Context or option changes while a first listing is in flight

    @Test func contextChangeDuringTheIgnoreCheckDoesNotApplyTheStaleFilter() async {
        let tree = await makeTree()
        let checker = FakeIgnoreChecker(ignored: [folderB])
        await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker))
        await checker.hold()
        let load = Task { await tree.loadRoot() }
        #expect(await Poll.until { await checker.heldCount == 1 }, "the root's first listing waits on the checker")
        await tree.setRepository(nil)
        await checker.release()
        await load.value
        #expect(!tree.isGitignoreAvailable)
        #expect(names(tree) == ["a", "b", "c.txt"], "filtered with a context that no longer applies")
    }

    @Test func contextArrivingDuringTheListerCallFiltersTheResult() async {
        let tree = await makeTree()
        let checker = FakeIgnoreChecker(ignored: [folderB])
        await lister.hold()
        let load = Task { await tree.loadRoot() }
        #expect(await Poll.until { await lister.heldCount == 1 })
        let context = Task { await tree.setRepository(TreeRepositoryContext(root: root, ignoreChecker: checker)) }
        #expect(await Poll.until { tree.isGitignoreAvailable })
        await lister.release()
        await load.value
        await context.value
        #expect(names(tree) == ["a", "c.txt"])
        #expect(tree.isRootLoaded)
    }

    @Test func hiddenToggleDuringTheFirstListingAppliesTheNewOption() async {
        let tree = await makeTree()
        await lister.hold()
        let load = Task { await tree.loadRoot() }
        #expect(await Poll.until { await lister.heldCount == 1 })
        let toggle = Task { await tree.setShowHiddenFiles(true) }
        #expect(await Poll.until { await lister.calls.count == 2 }, "the in-flight listing is listed again")
        await lister.release()
        await load.value
        await toggle.value
        #expect(names(tree) == ["a", "b", ".hidden", "c.txt"])
    }
}
