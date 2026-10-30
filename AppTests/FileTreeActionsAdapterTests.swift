import CoreKit
import Foundation
@testable import Kite
import Testing

/// Reveal, Open, Copy Path / Copy Relative Path, Open Terminal Here and Changes rows, over fakes.
/// Tree: `/project` holds folder `src` (with `main.swift`) and `README.md`.
@MainActor
struct FileTreeActionsAdapterTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private var src: URL {
        root.appending(path: "src", directoryHint: .isDirectory)
    }

    private var readme: URL {
        root.appending(path: "README.md", directoryHint: .notDirectory)
    }

    private func start(_ fixture: WorkspaceFixture) async -> (WorkspaceViewModel, Task<Void, Never>) {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("src", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return (workspace, task)
    }

    private func menu(_ name: String, in workspace: WorkspaceViewModel) throws -> FileContextMenu {
        let node = try #require(workspace.tree.rows.first { $0.node.name == name }).node
        return workspace.actions.menu(for: .treeItem(node))
    }

    @Test func copyPathAndCopyRelativePathWriteTheExactStrings() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let menu = try menu("README.md", in: workspace)
        workspace.actions.perform(.copyPath, from: menu)
        workspace.actions.perform(.copyRelativePath, from: menu)
        workspace.actions.perform(.copyPath, from: workspace.actions.menu(for: .treeBackground))
        #expect(fixture.pasteboard.written == ["/project/README.md", "README.md", "/project"])
    }

    @Test func revealAndOpenCallTheAdaptersWithTheURL() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let menu = try menu("README.md", in: workspace)
        workspace.actions.perform(.revealInFinder, from: menu)
        workspace.actions.perform(.openWithDefaultApp, from: menu)
        #expect(fixture.revealer.revealed == [readme])
        #expect(fixture.opener.opened == [readme])
        #expect(workspace.errorMessage == nil)
    }

    @Test func openFailureShowsTheBanner() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        fixture.opener.succeeds = false
        try workspace.actions.perform(.openWithDefaultApp, from: menu("README.md", in: workspace))
        let expected = FileActionError.openFailed(path: "/project/README.md").errorDescription
        #expect(expected?.contains("/project/README.md") == true)
        #expect(workspace.errorMessage == expected)
    }

    @Test func openTerminalHereUsesTheFolderOrTheFilesParent() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.terminal.canCreateTab })
        let tabsBefore = workspace.terminal.tabs.count
        try workspace.actions.perform(.openTerminalHere, from: menu("src", in: workspace))
        #expect(fixture.sessionProvider.configurations.last?.workingDirectory == src)
        try workspace.actions.perform(.openTerminalHere, from: menu("README.md", in: workspace))
        let fileParent = try #require(fixture.sessionProvider.configurations.last?.workingDirectory)
        #expect(fileParent.standardizedFileURL == root.standardizedFileURL)
        #expect(workspace.terminal.tabs.count == tabsBefore + 2)
        #expect(workspace.terminal.selectedTabID == workspace.terminal.tabs.last?.id)
    }

    @Test func restartKeepsTheTabsWorkingDirectory() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.terminal.canCreateTab })
        workspace.terminal.newTab(workingDirectory: src)
        let tab = try #require(workspace.terminal.tabs.last)
        workspace.terminal.restart(id: tab.id)
        #expect(fixture.sessionProvider.configurations.suffix(2).map(\.workingDirectory) == [src, src])
    }

    @Test func newTabWithoutAFolderStartsInTheProjectRoot() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        #expect(await Poll.until { workspace.terminal.canCreateTab })
        workspace.terminal.newTab()
        #expect(fixture.sessionProvider.configurations.last?.workingDirectory == root)
    }

    @Test func changeRowTargetIsTheRepositoryRootPlusItsPath() async {
        let fixture = WorkspaceFixture()
        let (workspace, task) = await start(fixture)
        defer { task.cancel() }
        let repository = URL(filePath: "/", directoryHint: .isDirectory)
        let modified = GitChangeRow(change: GitFileChange(
            path: "project/src/a b.swift", originalPath: nil, indexStatus: .unmodified, worktreeStatus: .modified,
            kind: .ordinary, isSubmodule: false
        ), section: .unstaged)
        let target = workspace.actions.changeTarget(for: modified, repositoryRoot: repository)
        #expect(target == .change(url: URL(filePath: "/project/src/a b.swift"), exists: true))
        let menu = workspace.actions.menu(for: target)
        workspace.actions.perform(.copyRelativePath, from: menu)
        #expect(fixture.pasteboard.written == ["src/a b.swift"])
    }

    @Test(arguments: [
        (GitFileStatus.unmodified, GitFileStatus.deleted, GitSectionKind.unstaged, false),
        (.deleted, .unmodified, .staged, false),
        (.modified, .deleted, .staged, false),
        (.added, .unmodified, .staged, true),
        (.unmodified, .modified, .unstaged, true),
    ])
    func deletedChangesAreMissingFromTheWorktree(
        index: GitFileStatus, worktree: GitFileStatus, section: GitSectionKind, exists: Bool
    ) {
        let row = GitChangeRow(change: GitFileChange(
            path: "a.txt", originalPath: nil, indexStatus: index, worktreeStatus: worktree,
            kind: .ordinary, isSubmodule: false
        ), section: section)
        #expect(row.isMissingFromWorktree == !exists)
    }
}
