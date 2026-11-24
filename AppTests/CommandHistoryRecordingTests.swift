import CoreKit
import Foundation
@testable import Kite
import Testing

/// Recording into the command history (brief 49 Peer 2, FR-TERM-20): every tab of a project's terminal panel records
/// into that project's history, only while Remember terminal commands is on; turning it off keeps what is saved.
@MainActor
struct CommandHistoryRecordingTests {
    private static let alpha = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let beta = URL(filePath: "/projects/beta", directoryHint: .isDirectory)
    private static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private static func command(_ text: String, exit: Int32 = 0) -> ShellCommand {
        ShellCommand(text: text, startedAt: start, finishedAt: start, exitStatus: exit)
    }

    /// A workspace of `project` whose terminal has `tabs` tabs open.
    private static func workspace(
        _ fixture: WorkspaceFixture, project: URL, tabs: Int = 1
    ) async -> WorkspaceViewModel {
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        while workspace.terminal.tabs.count < tabs {
            workspace.terminal.openTab(workingDirectory: project.appending(path: "Sources"))
        }
        return workspace
    }

    private static func session(_ workspace: WorkspaceViewModel, tab index: Int) throws -> FakeTerminalSession {
        try #require(workspace.terminal.tabs[index].session as? FakeTerminalSession)
    }

    private static func record(_ text: String, in session: FakeTerminalSession, _ workspace: WorkspaceViewModel) async {
        session.simulateShellCommand(command(text))
        await workspace.terminal.commandRecorder?.lastRecording?.value
    }

    @Test func aTabsCommandsGoToItsProjectsHistory() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture, project: Self.alpha)
        try await Self.record("swift build", in: Self.session(workspace, tab: 0), workspace)
        let recorded = await fixture.commandHistory.recorded
        #expect(recorded.map(\.text) == ["swift build"])
        #expect(recorded.map(\.project) == [Self.alpha])
        workspace.close()
    }

    @Test func twoTabsOfOneProjectShareItsHistoryWhateverTheirFolder() async throws {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture, project: Self.alpha, tabs: 2)
        try await Self.record("git status", in: Self.session(workspace, tab: 0), workspace)
        try await Self.record("make test", in: Self.session(workspace, tab: 1), workspace)
        let entries = try await fixture.commandHistory.entries(project: Self.alpha)
        #expect(entries.map(\.command) == ["make test", "git status"])
        workspace.close()
    }

    @Test func twoProjectsKeepTheirHistoriesApart() async throws {
        let fixture = WorkspaceFixture()
        let alpha = await Self.workspace(fixture, project: Self.alpha)
        let beta = await Self.workspace(fixture, project: Self.beta)
        try await Self.record("swift build", in: Self.session(alpha, tab: 0), alpha)
        try await Self.record("git status", in: Self.session(beta, tab: 0), beta)
        #expect(try await fixture.commandHistory.entries(project: Self.alpha).map(\.command) == ["swift build"])
        #expect(try await fixture.commandHistory.entries(project: Self.beta).map(\.command) == ["git status"])
        alpha.close()
        beta.close()
    }

    @Test func turningRecordingOffRecordsNothingAndKeepsWhatIsSaved() async throws {
        let fixture = WorkspaceFixture()
        let saved = CommandHistoryEntry(command: "swift build", lastRunAt: Self.start, lastExitStatus: 0, runCount: 3)
        await fixture.commandHistory.setEntries([saved], for: Self.alpha)
        fixture.store.set(false, for: AppSettings.terminalCommandHistory)
        let workspace = await Self.workspace(fixture, project: Self.alpha)
        try await Self.record("make test", in: Self.session(workspace, tab: 0), workspace)
        #expect(await fixture.commandHistory.recorded.isEmpty)
        #expect(await fixture.commandHistory.clearCount == 0)
        #expect(try await fixture.commandHistory.entries(project: Self.alpha) == [saved])
        // On again: recording resumes in the same running tab, with no dialog and nothing deleted.
        fixture.store.set(true, for: AppSettings.terminalCommandHistory)
        try await Self.record("make test", in: Self.session(workspace, tab: 0), workspace)
        #expect(try await fixture.commandHistory.entries(project: Self.alpha).map(\.command) == [
            "make test", "swift build",
        ])
        workspace.close()
    }

    @Test func theSettingIsOnByDefault() {
        #expect(AppSettings.terminalCommandHistory.name == "terminal.commandHistory")
        #expect(AppSettings.terminalCommandHistory.defaultValue)
    }

    @Test func closingTheProjectFlushesTheHistory() async {
        let fixture = WorkspaceFixture()
        let workspace = await Self.workspace(fixture, project: Self.alpha)
        workspace.close()
        #expect(await Poll.until { await fixture.commandHistory.flushCount == 1 })
    }

    @Test func theGeneralSwitchWritesTheSetting() {
        let store = FakeSettingsStore()
        let general = GeneralSettingsViewModel(store: store)
        #expect(general.commandHistory)
        general.commandHistory = false
        #expect(store.value(for: AppSettings.terminalCommandHistory) == false)
        #expect(GeneralSettingsViewModel(store: store).commandHistory == false)
    }
}
