import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Command History card's states and Clear History (brief 49 Peer 2, FR-TERM-21).
@MainActor
struct CommandHistoryStateTests {
    private typealias Cases = CommandHistoryViewModelTests

    @Test func anEmptyProjectSaysSo() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Cases.workspace(fixture, entries: [])
        await Cases.open(workspace)
        #expect(workspace.commandHistory.message == .empty)
        workspace.close()
    }

    @Test(arguments: [
        (ShellIntegrationStatus.off, CommandHistoryNotice.integrationOff),
        (.unsupportedShell("fish"), .unsupportedShell("fish")),
        (.waiting, .waiting),
    ])
    func anEmptyProjectExplainsWhyNoCommandComes(
        status: ShellIntegrationStatus, notice: CommandHistoryNotice
    ) async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Cases.workspace(fixture, entries: [], status: status)
        await Cases.open(workspace)
        #expect(workspace.commandHistory.message == .notice(notice))
        workspace.close()
    }

    @Test func integrationTurnedOffInSettingsIsTheNote() async throws {
        let fixture = WorkspaceFixture()
        fixture.store.set(false, for: AppSettings.terminalShellIntegration)
        let (workspace, _) = try await Cases.workspace(fixture)
        await Cases.open(workspace)
        #expect(workspace.commandHistory.listNotice == .integrationOff)
        #expect(workspace.commandHistory.rows.count == Cases.entries.count)
        workspace.close()
    }

    @Test func recordingOffStillListsTheSavedCommandsWithANote() async throws {
        let fixture = WorkspaceFixture()
        fixture.store.set(false, for: AppSettings.terminalCommandHistory)
        let (workspace, _) = try await Cases.workspace(fixture)
        await Cases.open(workspace)
        #expect(workspace.commandHistory.listNotice == .recordingOff)
        #expect(workspace.commandHistory.message == nil)
        #expect(workspace.commandHistory.rows.map(\.command) == Cases.entries.map(\.command))
        workspace.close()
    }

    @Test func theNoteFollowsTheActiveTabsStatus() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await Cases.workspace(fixture, status: .waiting)
        await Cases.open(workspace)
        #expect(workspace.commandHistory.listNotice == .waiting)
        session.simulateShellIntegrationStatus(.active)
        #expect(workspace.commandHistory.listNotice == nil)
        workspace.close()
    }

    @Test func anUnreadableHistoryShowsItsErrorWithClearHistory() async throws {
        let fixture = WorkspaceFixture()
        await fixture.commandHistory.failEntries(with: .unreadable)
        let (workspace, _) = try await Cases.workspace(fixture)
        await Cases.open(workspace)
        let message = try #require(CommandHistoryError.unreadable.errorDescription)
        #expect(workspace.commandHistory.message == .error(message))
        #expect(workspace.commandHistory.listNotice == nil)
        #expect(workspace.commandHistory.rows.isEmpty)
        workspace.close()
    }

    @Test func aCommandRecordedWhileTheCardIsShownAppears() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await Cases.workspace(fixture, entries: [])
        await Cases.open(workspace)
        session.simulateShellCommand(ShellCommand(
            text: "swift build", startedAt: Cases.start, finishedAt: Cases.start, exitStatus: 0
        ))
        #expect(await Poll.until { workspace.commandHistory.rows.map(\.command) == ["swift build"] })
        workspace.close()
    }

    @Test func clearAsksFirstAndClearsOnlyWhenConfirmed() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Cases.workspace(fixture)
        await Cases.open(workspace)
        let history = workspace.commandHistory
        history.requestClear()
        #expect(history.isConfirmingClear)
        #expect(await fixture.commandHistory.clearCount == 0)
        history.cancelClear()
        #expect(!history.isConfirmingClear)
        #expect(await fixture.commandHistory.clearCount == 0)
        #expect(history.rows.count == Cases.entries.count)
        history.requestClear()
        await history.confirmClear().value
        #expect(await fixture.commandHistory.clearCount == 1)
        #expect(history.rows.isEmpty)
        #expect(history.message == .empty)
        workspace.close()
    }

    @Test func clearFromTheMenuWorksWithTheCardClosedAndAFailureIsShown() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Cases.workspace(fixture)
        await fixture.commandHistory.failChanges(with: .cannotDelete)
        let history = workspace.commandHistory
        history.requestClear()
        #expect(history.isConfirmingClear)
        await history.confirmClear().value
        #expect(history.failureMessage == CommandHistoryError.cannotDelete.errorDescription)
        history.dismissFailure()
        #expect(history.failureMessage == nil)
        workspace.close()
    }

    @Test func aFailedRemoveIsShownAndTheListReadAgain() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await Cases.workspace(fixture)
        await Cases.open(workspace)
        await fixture.commandHistory.failChanges(with: .cannotWrite)
        let history = workspace.commandHistory
        #expect(history.deleteToBeginningOfLine())
        await history.lastTask?.value
        #expect(await Poll.until { history.rows.count == Cases.entries.count })
        #expect(history.failureMessage == CommandHistoryError.cannotWrite.errorDescription)
        workspace.close()
    }

    @Test func filterIsPure() {
        let entries = Cases.entries
        #expect(CommandHistoryFilter.entries(entries, matching: "").count == entries.count)
        #expect(CommandHistoryFilter.entries(entries, matching: "MAKE Test").map(\.command) == ["make test"])
        #expect(CommandHistoryFilter.entries(entries, matching: "status git").map(\.command) == ["git status"])
    }
}
