import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// The selection path (tree or Changes list) into the editor tabs of a workspace, migrated from the single-document
/// `EditorSelectionFlowTests`: switching files never asks any more (the dirty document stays open in its own tab);
/// the Save / Don't Save / Cancel cases moved to closing a tab (`EditorTabsCloseTests`). Also the window title, the
/// selection following the active tab, and tree renames / Move to Trash reaching the tabs. Preview tab claims run
/// with Settings › General › "Use preview tab" on (the default is off: `EditorTabsDefaultOpenTests`).
@MainActor
struct EditorTabsWorkspaceTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let first = EditorFixture.file
    private let second = EditorFixture.other

    private func workspace(usesPreviewTab: Bool = false) -> (WorkspaceFixture, WorkspaceViewModel) {
        let fixture = WorkspaceFixture()
        fixture.store.set(usesPreviewTab, for: AppSettings.editorUsesPreviewTab)
        fixture.textFiles.setText("one\n", at: first, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("two\n", at: second, fingerprint: FakeTextFileService.fingerprint(2))
        return (fixture, fixture.makeWorkspace(project: root))
    }

    @Test func cleanPreviewIsReplacedWithoutAsking() async {
        let (_, workspace) = workspace(usesPreviewTab: true)
        await workspace.select(first).value
        await workspace.select(second).value
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(workspace.editorTabs.tabs.map(\.url) == [second])
        #expect(workspace.editorTabs.activeEditor?.document?.url == second)
        #expect(workspace.selection == second)
    }

    @Test(arguments: [false, true])
    func switchingAwayFromADirtyDocumentKeepsItInItsTabWithoutAsking(usesPreviewTab: Bool) async throws {
        let (fixture, workspace) = workspace(usesPreviewTab: usesPreviewTab)
        await workspace.select(first).value
        let tab = try #require(workspace.editorTabs.activeTab)
        let document = try #require(tab.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: tab.editor))
        defer { hosted.close() }
        hosted.type("x")

        await workspace.select(second).value

        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(workspace.editorTabs.tabs.map(\.url) == [first, second])
        #expect(workspace.editorTabs.activeEditor?.document?.url == second)
        #expect(tab.isDirty)
        #expect(!tab.isPreview, "a permanent tab, or the edited preview pinned")
        #expect(fixture.textFiles.saves.isEmpty)
    }

    @Test func activatingATabMovesTheSelectionWithoutReopening() async throws {
        let (fixture, workspace) = workspace()
        await workspace.select(first).value
        await workspace.editorTabs.open(second, mode: .permanent)
        let loads = fixture.textFiles.loads
        try await workspace.editorTabs.activate(#require(workspace.editorTabs.tab(for: first)).id)
        #expect(workspace.selection == first)
        #expect(fixture.textFiles.loads == loads)
    }

    @Test func clearingTheSelectionKeepsTheTabs() async {
        let (_, workspace) = workspace()
        await workspace.select(first).value
        await workspace.select(nil).value
        #expect(workspace.editorTabs.activeEditor?.document?.url == first)
        #expect(workspace.selection == nil)
    }

    @Test func changesRowURLIsTheRepositoryRootPlusItsPath() {
        let repository = URL(filePath: "/repo", directoryHint: .isDirectory)
        let modified = GitChangeRow(change: GitStatusFactory.change("src/a b.swift"), section: .unstaged)
        #expect(modified.url(in: repository) == URL(filePath: "/repo/src/a b.swift"))
        let renamed = GitChangeRow(
            change: GitStatusFactory.change("new/name.swift", originalPath: "old/name.swift"),
            section: .staged
        )
        #expect(renamed.url(in: repository) == URL(filePath: "/repo/new/name.swift"))
    }

    @Test func selectingADeletedChangesRowShowsTheNotFoundNoticeNotTheBanner() async {
        let fixture = WorkspaceFixture()
        let deleted = URL(filePath: "/project/gone.swift")
        fixture.textFiles.setLoad(.failure(.notFound(path: "/project/gone.swift")), for: deleted)
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(deleted).value
        #expect(workspace.editorTabs.activeEditor?.notice == .notFound)
        #expect(workspace.errorMessage == nil)
        #expect(workspace.detail.content == .none)
    }

    @Test func windowTitleNamesTheActiveTab() async {
        let (fixture, workspace) = workspace()
        let folder = EditorFixture.folder
        fixture.textFiles.setLoad(.failure(.isDirectory(path: folder.path(percentEncoded: false))), for: folder)
        #expect(workspace.windowTitle == "project")
        await workspace.select(first).value
        #expect(workspace.windowTitle == "main.swift — project")
        await workspace.select(EditorFixture.folder).value
        #expect(workspace.windowTitle == "project", "a folder's Get Info: no active tab")
    }

    /// Starts the workspace with folder `src` (holding the open files) listed at the root.
    private func started(_ fixture: WorkspaceFixture) async -> (WorkspaceViewModel, Task<Void, Never>) {
        await fixture.lister.setChildren([FileNodeFactory.folder("src", in: root)], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let task = Task { await workspace.start() }
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        return (workspace, task)
    }

    @Test func renamingTheFolderInTheTreeRepointsTheDirtyTabInsideIt() async throws {
        let (fixture, _) = workspace()
        let (workspace, task) = await started(fixture)
        defer { task.cancel() }
        await workspace.select(first).value
        let tab = try #require(workspace.editorTabs.activeTab)
        let document = try #require(tab.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: tab.editor))
        defer { hosted.close() }
        hosted.type("x")
        let newFolder = root.appending(path: "source", directoryHint: .notDirectory)
        fixture.textFiles.setLoad(.failure(.isDirectory(path: "/project/source")), for: newFolder)

        let src = try #require(workspace.tree.rows.first { $0.node.name == "src" }).node
        workspace.actions.perform(.rename, from: workspace.actions.menu(for: .treeItem(src)))
        workspace.actions.updatePromptText("source")
        await workspace.actions.confirmPrompt()

        #expect(tab.url.path(percentEncoded: false) == "/project/source/main.swift")
        #expect(tab.editor.document?.buffer === document.buffer)
        #expect(tab.isDirty)
        #expect(workspace.selection == newFolder)
        let stored = fixture.store.value(for: AppSettings.editorOpenTabs).first?.tabs.map(\.url)
        #expect(stored?.map { $0.path(percentEncoded: false) } == ["/project/source/main.swift"])
    }

    @Test func trashingTheFolderMarksTheTabInsideItDeletedAndKeepsItsText() async throws {
        let (fixture, _) = workspace()
        let (workspace, task) = await started(fixture)
        defer { task.cancel() }
        await workspace.select(first).value
        let tab = try #require(workspace.editorTabs.activeTab)
        fixture.textFiles.setFingerprint(.success(nil), for: first)

        workspace.actions.requestTrash(EditorFixture.folder)
        try await workspace.actions.confirmTrash(#require(workspace.actions.pendingTrash))

        #expect(tab.editor.document?.isDeletedOnDisk == true)
        #expect(tab.editor.document?.buffer.text == "one\n")
        #expect(workspace.editorTabs.tabs.count == 1, "the tab stays open")
    }
}
