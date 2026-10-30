import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// One selection path (tree or Changes list) into the editor, and Save / Don't Save / Cancel before leaving a dirty
/// document (switching files, closing the window, quitting).
@MainActor
struct EditorSelectionFlowTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let first = EditorFixture.file
    private let second = EditorFixture.other

    /// A workspace with `first` open and typed into (dirty), and `second` on disk.
    private func dirtyWorkspace() async throws -> (WorkspaceFixture, WorkspaceViewModel, HostedEditor) {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("one\n", at: first, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("two\n", at: second, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(first).value
        let document = try #require(workspace.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: workspace.editor))
        hosted.type("x")
        #expect(workspace.editor.isDirty)
        return (fixture, workspace, hosted)
    }

    /// Selects `url` and waits for the question.
    private func selectAndWaitForPrompt(_ url: URL, in workspace: WorkspaceViewModel) async -> Task<Void, Never> {
        let task = workspace.select(url)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        return task
    }

    @Test func cleanDocumentSwitchesWithoutAsking() async {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("one\n", at: first, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("two\n", at: second, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(first).value
        await workspace.select(second).value
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(workspace.editor.document?.url == second)
        #expect(workspace.selection == second)
    }

    @Test func switchingWhileDirtyAsksAndCancelKeepsTheDocumentAndRevertsTheSelection() async throws {
        let (fixture, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        let task = await selectAndWaitForPrompt(second, in: workspace)
        #expect(workspace.selection == second, "the clicked row shows selected while asking")
        #expect(workspace.unsavedChanges.prompt?.fileName == "main.swift")
        #expect(workspace.unsavedChanges.prompt?.reason == .switchFile)

        workspace.unsavedChanges.answer(.cancel)
        await task.value

        #expect(workspace.selection == first)
        #expect(workspace.editor.document?.url == first)
        #expect(workspace.editor.isDirty)
        #expect(fixture.textFiles.saves.isEmpty)
    }

    @Test func saveWritesThenSwitches() async throws {
        let (fixture, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        let task = await selectAndWaitForPrompt(second, in: workspace)
        workspace.unsavedChanges.answer(.save)
        await task.value
        #expect(fixture.textFiles.saves.map(\.text) == ["xone\n"])
        #expect(fixture.textFiles.saves.first?.url == first)
        #expect(workspace.editor.document?.url == second)
        #expect(workspace.selection == second)
    }

    @Test func dontSaveSwitchesWithoutWriting() async throws {
        let (fixture, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        let task = await selectAndWaitForPrompt(second, in: workspace)
        workspace.unsavedChanges.answer(.dontSave)
        await task.value
        #expect(fixture.textFiles.saves.isEmpty)
        #expect(workspace.editor.document?.url == second)
        #expect(!workspace.editor.isDirty)
    }

    @Test func failedSaveKeepsTheDocumentShowsTheBannerAndRevertsTheSelection() async throws {
        let (fixture, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        fixture.textFiles.setSaveResult(.failure(.writeFailed(path: "/project/src/main.swift")))
        let task = await selectAndWaitForPrompt(second, in: workspace)
        workspace.unsavedChanges.answer(.save)
        await task.value
        #expect(workspace.editor.document?.url == first)
        #expect(workspace.editor.isDirty)
        #expect(workspace.selection == first)
        #expect(workspace.errorMessage == TextFileError.writeFailed(path: "/project/src/main.swift").errorDescription)
    }

    @Test func aNewerQuestionCancelsThePendingOne() async throws {
        let (_, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        let firstTask = await selectAndWaitForPrompt(second, in: workspace)
        let pending = workspace.unsavedChanges.prompt?.id
        let secondTask = workspace.select(root)
        #expect(await Poll
            .until { workspace.unsavedChanges.prompt?.id != pending && workspace.unsavedChanges.prompt != nil })
        await firstTask.value
        workspace.unsavedChanges.answer(.cancel)
        await secondTask.value
        #expect(workspace.editor.document?.url == first)
        #expect(workspace.selection == first)
    }

    @Test func dismissingTheDialogCancels() async throws {
        let (_, workspace, hosted) = try await dirtyWorkspace()
        defer { hosted.close() }
        let task = await selectAndWaitForPrompt(second, in: workspace)
        workspace.unsavedChanges.dismissed(workspace.unsavedChanges.prompt?.id)
        await task.value
        #expect(workspace.editor.document?.url == first)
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
        #expect(workspace.editor.notice == .notFound)
        #expect(workspace.errorMessage == nil)
        #expect(workspace.detail.content == .none)
    }

    @Test func windowTitleNamesTheOpenFile() async {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("a", at: first, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        #expect(workspace.windowTitle == "project")
        await workspace.select(first).value
        #expect(workspace.windowTitle == "main.swift — project")
    }
}
