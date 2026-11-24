import CoreKit
import Foundation
@testable import Kite
import Testing

/// Review C-m5: Mark resolved asks about the file's unsaved edits before it reads the file (git takes the file on
/// disk, so the count must come after a Save); it reads only files git lists as conflicted; and a count that ends once
/// the project is hidden asks nothing.
@MainActor
@Suite(.serialized) // Hosted editors.
struct GitMarkResolvedOrderTests {
    typealias Factory = GitStatusFactory

    private static let markers = "<<<<<<< HEAD\nmain\n=======\nother\n>>>>>>> other\n"
    private static let conflictedFile = Factory.root.appending(path: "c.txt")
    private static let envFile = Factory.root.appending(path: ".env")
    private static let c = GitRepositoryPath("c.txt")

    private func started() async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let fixture = WorkspaceFixture(
            gitResult: .success(Factory.status(changes: [
                Factory.change("c.txt", kind: .unmerged),
                Factory.change(".env", worktree: .modified),
            ])),
            watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        fixture.textFiles.setText(
            Self.markers, at: Self.conflictedFile, fingerprint: FakeTextFileService.fingerprint(1)
        )
        fixture.textFiles.setText("SECRET=1\n", at: Self.envFile, fingerprint: FakeTextFileService.fingerprint(2))
        let workspace = fixture.makeWorkspace(project: Factory.root)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        return (fixture, workspace)
    }

    /// c.txt open in a hosted editor with an unsaved edit; the caller closes the editor.
    private func editConflictedFile(in workspace: WorkspaceViewModel) async throws -> HostedEditor {
        await workspace.editorTabs.open(Self.conflictedFile, mode: .permanent)
        let editor = try #require(workspace.editorTabs.activeTab?.editor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        hosted.type("x")
        #expect(editor.isDirty)
        return hosted
    }

    private func loads(of url: URL, _ fixture: WorkspaceFixture) -> Int {
        fixture.textFiles.loads.count { $0 == url }
    }

    /// Failed before the fix: the file on disk was counted first and "Mark resolved anyway?" asked, though the user
    /// had resolved the markers in the editor without saving. Now the save question comes first; after Save the file
    /// on disk has no markers and is marked at once.
    @Test func theUnsavedEditsAreAskedAboutFirst() async throws {
        let (fixture, workspace) = await started()
        let hosted = try await editConflictedFile(in: workspace)
        defer { hosted.close() }
        let model = workspace.changes
        let loadsBefore = loads(of: Self.conflictedFile, fixture)
        model.perform(.markResolved, on: Self.c)
        let prompter = workspace.unsavedChanges
        #expect(await Poll.until { prompter.prompt != nil }, "the save question comes first")
        #expect(prompter.prompt?.fileNames == ["c.txt"])
        #expect(prompter.prompt?.reason == .markResolved)
        #expect(model.markResolvedQuestion == nil)
        #expect(loads(of: Self.conflictedFile, fixture) == loadsBefore, "the file is not read before the answer")
        // Save writes the editor's text, which no longer has the markers.
        fixture.textFiles.setText(
            "resolved\n",
            at: Self.conflictedFile,
            fingerprint: FakeTextFileService.fingerprint(3)
        )
        prompter.answer(.save)
        await model.waitUntilIdle()
        #expect(fixture.textFiles.saves.map(\.url) == [Self.conflictedFile])
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls == [.stage([Self.c])])
    }

    /// Don't Save: git takes the file on disk, which still has its markers, so the question about them follows.
    @Test func dontSaveCountsTheFileOnDisk() async throws {
        let (fixture, workspace) = await started()
        let hosted = try await editConflictedFile(in: workspace)
        defer { hosted.close() }
        let model = workspace.changes
        model.perform(.markResolved, on: Self.c)
        let prompter = workspace.unsavedChanges
        #expect(await Poll.until { prompter.prompt != nil })
        prompter.answer(.dontSave)
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion?.remaining == 1)
        #expect(fixture.textFiles.saves.isEmpty)
        #expect(await fixture.index.calls.isEmpty)
    }

    @Test func cancelOnTheSaveQuestionMarksNothing() async throws {
        let (fixture, workspace) = await started()
        let hosted = try await editConflictedFile(in: workspace)
        defer { hosted.close() }
        let model = workspace.changes
        model.perform(.markResolved, on: Self.c)
        let prompter = workspace.unsavedChanges
        #expect(await Poll.until { prompter.prompt != nil })
        prompter.answer(.cancel)
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls.isEmpty)
    }

    /// Failed before the fix: a path git does not list as conflicted (here a `.env` file) was read to count markers.
    @Test func onlyFilesGitListsAsConflictedAreRead() async {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        model.perform(.markResolved, on: GitRepositoryPath(".env"))
        await model.waitUntilIdle()
        #expect(loads(of: Self.envFile, fixture) == 0)
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls.isEmpty)
    }

    /// Failed before the fix: the count ended after ⌥⌘N had shown another project of the window, and the question
    /// would have been shown over that project.
    @Test func aCountThatEndsWhileTheProjectIsHiddenAsksNothing() async {
        let (fixture, workspace) = await started()
        let model = workspace.changes
        fixture.textFiles.hold(Self.conflictedFile)
        model.perform(.markResolved, on: Self.c)
        #expect(await Poll.until { loads(of: Self.conflictedFile, fixture) == 1 })
        workspace.projectWillHide()
        fixture.textFiles.releaseLoads()
        await model.waitUntilIdle()
        #expect(model.markResolvedQuestion == nil)
        #expect(await fixture.index.calls.isEmpty)
    }

    /// The save question says what Save and Don't Save do here: git takes the file on disk; the edits stay in the tab.
    @Test func theSaveQuestionSaysGitTakesTheFileOnDisk() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let one = UnsavedChangesPrompt(fileNames: ["c.txt"], reason: .markResolved)
        let several = UnsavedChangesPrompt(fileNames: ["c.txt", "d.txt"], reason: .markResolved)
        let closing = UnsavedChangesPrompt(fileNames: ["c.txt"], reason: .closeTab)
        #expect(one.message(bundle: english) == "Save writes your changes before Git marks the file resolved. "
            + "Don't Save marks the saved version; your changes stay open in the editor tab.")
        #expect(several.message(bundle: english).hasPrefix("c.txt\nd.txt\n\nSave All writes your changes"))
        #expect(one.message(bundle: vietnamese).hasPrefix("Lưu sẽ ghi các thay đổi"))
        #expect(several.message(bundle: vietnamese).contains("Lưu tất cả sẽ ghi"))
        #expect(one.message(bundle: vietnamese) != closing.message(bundle: vietnamese))
    }
}
