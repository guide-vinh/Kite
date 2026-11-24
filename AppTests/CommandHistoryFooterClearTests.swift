import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX2-07, UX2-08: the footer offers Clear History… only with commands to clear, and not when the error's message
/// already offers it.
@MainActor
struct CommandHistoryFooterClearTests {
    @Test func offeredWithCommandsAlsoWhenTheFilterMatchesNone() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await CommandHistoryViewModelTests.workspace(fixture)
        await CommandHistoryViewModelTests.open(workspace)
        #expect(workspace.commandHistory.footerOffersClear)
        workspace.commandHistory.query = "no such command"
        #expect(workspace.commandHistory.message == .noMatches)
        #expect(workspace.commandHistory.footerOffersClear)
    }

    @Test func notOfferedWithNothingToClear() async throws {
        for status in [ShellIntegrationStatus.active, .off] {
            let fixture = WorkspaceFixture()
            let (workspace, _) = try await CommandHistoryViewModelTests.workspace(fixture, entries: [], status: status)
            await CommandHistoryViewModelTests.open(workspace)
            #expect(workspace.commandHistory.message != nil, "\(status)")
            #expect(!workspace.commandHistory.footerOffersClear, "\(status)")
        }
    }

    @Test func notOfferedTwiceWithTheError() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await CommandHistoryViewModelTests.workspace(fixture)
        await fixture.commandHistory.failEntries(with: .unreadable)
        await CommandHistoryViewModelTests.open(workspace)
        guard case .error = workspace.commandHistory.message else {
            Issue.record("expected the error message, got \(String(describing: workspace.commandHistory.message))")
            return
        }
        #expect(!workspace.commandHistory.footerOffersClear)
    }
}
