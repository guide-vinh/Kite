import CoreKit
import Foundation
@testable import Kite
import Testing

/// A discard under an editor with unsaved edits (brief 29B round 2): real git, real file service, a hosted real editor.
/// Only the file event comes from a fake watcher, which delivers it through the workspace's own stream.
@MainActor
@Suite(.serialized)
struct GitChangesEditorDiscardTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// A tracked file's discard goes through the disk-change flow: the unsaved text stays, the banner asks.
    @Test func aDiscardKeepsTheUnsavedTextAndShowsTheBanner() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("a.txt", "committed\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first"])
        try repository.write("a.txt", "on disk\n")
        let watcher = FakeFileWatcher()
        let live = LiveWorkspace(repository: repository, loggerFactory: loggerFactory, watcher: watcher)
        defer { live.files.remove() }
        let started = Task { await live.workspace.start() }
        #expect(await Poll.until { live.hasStatus && !watcher.roots.isEmpty })

        let file = repository.url("a.txt")
        await live.workspace.editorTabs.open(file, mode: .permanent)
        let editor = try #require(live.workspace.editorTabs.activeTab?.editor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }
        hosted.type("mine ")
        #expect(editor.isDirty)

        let model = live.workspace.changes
        model.userSelected([GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt"))])
        model.requestDiscardOfSelection()
        await model.waitUntilCountsLoad()
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(try String(contentsOf: file, encoding: .utf8) == "committed\n")

        watcher.send(FileChangeEvent(
            directories: [file.deletingLastPathComponent()], gitMetadataChanged: false, requiresRescan: false
        ))
        #expect(await Poll.until { editor.document?.pendingExternalChange != nil }, "the banner's condition")
        #expect(document.buffer.text == "mine on disk\n", "the buffer keeps the edit")
        #expect(editor.isDirty)
        watcher.finish()
        await started.value
    }

    /// An untracked file with unsaved edits, the card confirmed: the question comes first, and nothing has moved.
    private func askAboutUnsavedUntrackedFile(
        in repository: TemporaryGitRepository
    ) async throws -> UnsavedDiscard {
        try repository.write("u.txt", "on disk\n")
        let watcher = FakeFileWatcher()
        let live = LiveWorkspace(repository: repository, loggerFactory: loggerFactory, watcher: watcher)
        let started = Task { await live.workspace.start() }
        #expect(await Poll.until { live.hasStatus && !watcher.roots.isEmpty })

        let file = repository.url("u.txt")
        await live.workspace.editorTabs.open(file, mode: .permanent)
        let editor = try #require(live.workspace.editorTabs.activeTab?.editor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        hosted.type("mine ")
        #expect(editor.isDirty)

        let model = live.workspace.changes
        model.userSelected([GitChangeRowID(section: .untracked, path: GitRepositoryPath("u.txt"))])
        model.requestDiscardOfSelection()
        await model.waitUntilCountsLoad()
        #expect(model.discardRequest != nil)
        model.confirmDiscard()
        let prompter = live.workspace.unsavedChanges
        #expect(await Poll.until { prompter.prompt != nil }, "the question comes first")
        #expect(prompter.prompt?.fileNames == ["u.txt"])
        #expect(prompter.prompt?.reason == .moveToTrash)
        #expect(await live.files.trashed.isEmpty, "nothing moves before the answer")
        #expect(try String(contentsOf: file, encoding: .utf8) == "on disk\n")
        return UnsavedDiscard(
            live: live,
            watcher: watcher,
            started: started,
            hosted: hosted,
            file: file,
            editor: editor
        )
    }

    @Test func cancelOnTheUnsavedQuestionLeavesTheFileAndTheBufferAlone() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        let discard = try await askAboutUnsavedUntrackedFile(in: repository)
        discard.live.workspace.unsavedChanges.answer(.cancel)
        await discard.live.workspace.changes.waitUntilIdle()
        #expect(await discard.live.files.trashed.isEmpty)
        #expect(try String(contentsOf: discard.file, encoding: .utf8) == "on disk\n")
        #expect(discard.editor.document?.buffer.text == "mine on disk\n")
        #expect(discard.editor.isDirty)
        await discard.finish()
    }

    @Test func dontSaveMovesTheFileAsItIsOnDisk() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        let discard = try await askAboutUnsavedUntrackedFile(in: repository)
        discard.live.workspace.unsavedChanges.answer(.dontSave)
        await discard.live.workspace.changes.waitUntilIdle()
        #expect(await discard.live.files.trashed.map(\.lastPathComponent) == ["u.txt"])
        #expect(try await discard.trashedText() == "on disk\n")
        await discard.finish()
    }

    @Test func saveWritesTheEditBeforeTheMove() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        let discard = try await askAboutUnsavedUntrackedFile(in: repository)
        discard.live.workspace.unsavedChanges.answer(.save)
        await discard.live.workspace.changes.waitUntilIdle()
        #expect(await discard.live.files.trashed.map(\.lastPathComponent) == ["u.txt"])
        #expect(try await discard.trashedText() == "mine on disk\n")
        await discard.finish()
    }
}

/// A discard waiting on the unsaved-changes question.
@MainActor
private struct UnsavedDiscard {
    let live: LiveWorkspace
    let watcher: FakeFileWatcher
    let started: Task<Void, Never>
    let hosted: HostedEditor
    let file: URL
    let editor: EditorViewModel

    /// The one file in the fake trash.
    func trashedText() async throws -> String {
        let files = FileManager.default.enumerator(at: live.files.trash, includingPropertiesForKeys: nil)
        let urls = try #require(files?.allObjects as? [URL])
        let trashed = try #require(urls.first { $0.lastPathComponent == file.lastPathComponent })
        return try String(contentsOf: trashed, encoding: .utf8)
    }

    func finish() async {
        hosted.close()
        live.files.remove()
        watcher.finish()
        await started.value
    }
}
