import CoreKit
import Foundation
@testable import Kite
import Testing

/// Closing a project window and quitting while terminal tabs run something other than their idle shell: one
/// Terminate / Cancel question first, then the unsaved-changes questions.
@MainActor
struct TerminalWindowCloseConfirmationTests {
    private static let busyNames = ["claude", "node"]

    /// A workspace whose terminal has `tabCount` open tabs over fake sessions.
    private func workspace(
        project: String = "/project",
        tabCount: Int = 2
    ) async -> (WorkspaceFixture, WorkspaceViewModel) {
        let fixture = WorkspaceFixture()
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let root = URL(filePath: project, directoryHint: .isDirectory)
        let workspace = fixture.makeWorkspace(project: root, loader: loader)
        await loader.load()
        await workspace.terminal.activate()
        for _ in 1 ..< tabCount {
            workspace.terminal.newTab()
        }
        return (fixture, workspace)
    }

    /// Makes the workspace's active editor tab dirty (the opened document gets one typed character).
    private func makeDirty(_ fixture: WorkspaceFixture, _ workspace: WorkspaceViewModel) async throws -> HostedEditor {
        let file = EditorFixture.file
        fixture.textFiles.setText("one\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.select(file).value
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        hosted.type("x")
        return hosted
    }

    @Test func idleTabsOnlyCloseWithoutAsking() async {
        let (fixture, workspace) = await workspace()
        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) } == false, "running sessions are probed first")
        #expect(await Poll.until { closes.count == 1 })
        #expect(workspace.terminal.terminationPrompter.prompt == nil)
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.foregroundProbeCount == 1 })
    }

    @Test func busyWindowAsksOnceListingOnlyTheBusyTabs() async throws {
        let (fixture, workspace) = await workspace(tabCount: 3)
        let sessions = fixture.sessionProvider.sessions
        sessions[1].foregroundActivityResult = .running(processNames: Self.busyNames)
        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) } == false)
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        let prompt = try #require(workspace.terminal.terminationPrompter.prompt)
        #expect(prompt.scope == .window)
        #expect(prompt.entries.map(\.tabID) == [workspace.terminal.tabs[1].id])
        #expect(prompt.entries.first?.processNames == Self.busyNames)
        workspace.terminal.terminationPrompter.answer(true)
        #expect(await Poll.until { closes.count == 1 })
    }

    @Test func cancelKeepsTheWindowAndItsSessions() async throws {
        let (fixture, workspace) = await workspace()
        fixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: Self.busyNames)
        let closes = CallRecorder<Void>()
        _ = workspace.shouldCloseWindow { closes.record(()) }
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        workspace.terminal.terminationPrompter.answer(false)
        try await Task.sleep(for: Poll.interval * 4)
        #expect(closes.count == 0)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.terminateCount == 0 })
        #expect(workspace.terminal.tabs.count == 2)
    }

    @Test func busyAndDirtyAsksTerminalFirstThenUnsaved() async throws {
        let (fixture, workspace) = await workspace()
        let hosted = try await makeDirty(fixture, workspace)
        defer { hosted.close() }
        fixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: Self.busyNames)
        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) } == false)
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        #expect(workspace.unsavedChanges.prompt == nil, "the terminal question comes first")
        workspace.terminal.terminationPrompter.answer(true)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .closeWindow })
        #expect(closes.count == 0)
        workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { closes.count == 1 })
    }

    @Test func cancelAtTheTerminalQuestionSkipsTheUnsavedQuestion() async throws {
        let (fixture, workspace) = await workspace()
        let hosted = try await makeDirty(fixture, workspace)
        defer { hosted.close() }
        fixture.sessionProvider.sessions[1].foregroundActivityResult = .running(processNames: Self.busyNames)
        let closes = CallRecorder<Void>()
        _ = workspace.shouldCloseWindow { closes.record(()) }
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        workspace.terminal.terminationPrompter.answer(false)
        try await Task.sleep(for: Poll.interval * 4)
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(closes.count == 0)
    }

    @Test func quitWithIdleTabsOnlyAndNothingDirtyRepliesQuit() async {
        let (_, workspace) = await workspace()
        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateLater)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
        #expect(workspace.terminal.terminationPrompter.prompt == nil)
    }

    @Test func quitWithoutRunningSessionsOrChangesTerminatesNow() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: URL(filePath: "/project", directoryHint: .isDirectory))
        let terminationGuard = TerminationGuard { [workspace] }
        #expect(terminationGuard.shouldTerminate { _ in } == .terminateNow)
    }

    @Test func quitAsksOnceForEveryWindowsBusyTabs() async throws {
        let (firstFixture, first) = await workspace(project: "/alpha", tabCount: 1)
        let (secondFixture, second) = await workspace(project: "/beta", tabCount: 1)
        firstFixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: ["claude"])
        secondFixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: ["node"])
        let terminationGuard = TerminationGuard { [first, second] }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateLater)
        #expect(await Poll.until { first.terminal.terminationPrompter.prompt != nil })
        let prompt = try #require(first.terminal.terminationPrompter.prompt)
        #expect(second.terminal.terminationPrompter.prompt == nil, "one question for all windows")
        #expect(prompt.scope == .quit)
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(prompt.title(bundle: english, locale: Locale(identifier: "en"))
            == "Do you want to terminate running processes in all windows?")
        #expect(prompt.entries.map(\.projectName) == ["alpha", "beta"])
        #expect(prompt.entries.map(\.processNames) == [["claude"], ["node"]])
        first.terminal.terminationPrompter.answer(true)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
    }

    @Test func cancelAtTheQuitQuestionCancelsTheQuit() async throws {
        let (fixture, workspace) = await workspace()
        let hosted = try await makeDirty(fixture, workspace)
        defer { hosted.close() }
        fixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: Self.busyNames)
        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        _ = terminationGuard.shouldTerminate { replies.record($0) }
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt?.scope == .quit })
        workspace.terminal.terminationPrompter.answer(false)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [false])
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.terminateCount == 0 })
    }
}
