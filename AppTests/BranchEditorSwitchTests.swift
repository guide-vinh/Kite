import CoreKit
import Foundation
@testable import Kite
import Testing

/// A real `git switch` under an editor with unsaved edits: real git, real file service, a hosted real editor. Only the
/// file event comes from a fake watcher, which delivers it through the workspace's own stream.
@MainActor
@Suite(.serialized)
struct BranchEditorSwitchTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// `main` (a.txt = "main") and `other` (a.txt = "other"), on `main`.
    private func twoBranches(_ repository: TemporaryGitRepository) async throws {
        try await repository.run(["switch", "--quiet", "--create", "main"])
        try repository.write("a.txt", "main\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "main files"])
        try await repository.run(["switch", "--quiet", "--create", "other"])
        try repository.write("a.txt", "other\n")
        try await repository.run(["commit", "--quiet", "-am", "other files"])
        try await repository.run(["switch", "--quiet", "main"])
    }

    @Test func aSwitchKeepsTheUnsavedTextAndShowsTheBanner() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        let watcher = FakeFileWatcher()
        let live = LiveWorkspace(repository: repository, loggerFactory: loggerFactory, watcher: watcher)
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

        let popup = live.workspace.branchPopup
        popup.present()
        await popup.loadTask?.value
        let row = try #require(popup.content.rows.first { $0.title == "other" })
        popup.confirm(row)
        await popup.waitUntilOperationEnds()
        await live.workspace.git.waitUntilIdle()
        #expect(!popup.isPresented, "git did not refuse: the edit is in the buffer, not on disk")
        #expect(try await repository.output(["symbolic-ref", "--short", "HEAD"]) == "other\n")
        #expect(try String(contentsOf: file, encoding: .utf8) == "other\n")

        watcher.send(FileChangeEvent(
            directories: [file.deletingLastPathComponent()], gitMetadataChanged: false, requiresRescan: false
        ))
        #expect(await Poll.until { editor.document?.pendingExternalChange != nil }, "the banner's condition")
        #expect(document.buffer.text == "mine main\n")
        #expect(editor.isDirty)

        watcher.finish()
        await started.value
    }
}
