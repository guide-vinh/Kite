import CoreKit
import Foundation
@testable import Kite
import Testing

/// Closing a terminal tab (× and ⌘W) asks "terminate running processes?" only when the tab's foreground process is
/// something other than its idle shell.
@MainActor
struct TerminalTabCloseConfirmationTests {
    private let fixture = TerminalTestFixture()
    private static let busyNames = ["claude", "node"]

    /// An activated view model and its first tab's fake session, reporting `activity`.
    private func firstTab(
        _ activity: TerminalForegroundActivity = .idle
    ) async throws -> (TerminalTabsViewModel, TerminalTab, FakeTerminalSession) {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.foregroundActivityResult = activity
        return (viewModel, tab, session)
    }

    @Test func idleTabClosesWithoutAsking() async throws {
        let (viewModel, tab, session) = try await firstTab()
        await viewModel.requestCloseTab(id: tab.id).value
        #expect(viewModel.tabs.isEmpty)
        #expect(viewModel.terminationPrompter.prompt == nil)
        #expect(session.foregroundProbeCount == 1)
        #expect(session.terminateCount == 1)
    }

    /// FIXBASICS: `sleep 300 &` or `sleep 300 & wait` leaves the shell in the foreground; its job still ends with the
    /// tab, so the tab asks, like Terminal.app.
    @Test func shellWithABackgroundJobAsks() async throws {
        let (viewModel, tab, session) = try await firstTab()
        session.shellJobsResult = .running(processNames: ["sleep"])
        let request = viewModel.requestCloseTab(id: tab.id)
        #expect(await Poll.until { viewModel.terminationPrompter.prompt != nil })
        let prompt = try #require(viewModel.terminationPrompter.prompt)
        #expect(prompt.entries == [TerminalBusyTab(tabID: tab.id, title: tab.title, processNames: ["sleep"])])
        viewModel.terminationPrompter.answer(false)
        await request.value
        #expect(viewModel.tabs.map(\.id) == [tab.id])
        #expect(session.terminateCount == 0)
    }

    @Test func exitedTabClosesWithoutProbing() async throws {
        let (viewModel, tab, session) = try await firstTab(.running(processNames: Self.busyNames))
        session.simulateExit(.exited(0))
        viewModel.requestCloseTab(id: tab.id)
        #expect(viewModel.tabs.isEmpty, "a tab without a running shell closes at once")
        #expect(session.foregroundProbeCount == 0)
        #expect(viewModel.terminationPrompter.prompt == nil)
    }

    @Test func busyTabAsksWithItsProcessNames() async throws {
        let (viewModel, tab, session) = try await firstTab(.running(processNames: Self.busyNames))
        let request = viewModel.requestCloseTab(id: tab.id)
        #expect(await Poll.until { viewModel.terminationPrompter.prompt != nil })
        let prompt = try #require(viewModel.terminationPrompter.prompt)
        #expect(prompt.scope == .tab)
        #expect(prompt.entries == [TerminalBusyTab(tabID: tab.id, title: tab.title, processNames: Self.busyNames)])
        viewModel.terminationPrompter.answer(false)
        await request.value
        #expect(session.terminateCount == 0)
    }

    @Test func cancelKeepsTheTabAndItsSession() async throws {
        let (viewModel, tab, session) = try await firstTab(.running(processNames: Self.busyNames))
        let request = viewModel.requestCloseTab(id: tab.id)
        #expect(await Poll.until { viewModel.terminationPrompter.prompt != nil })
        viewModel.terminationPrompter.answer(false)
        await request.value
        #expect(viewModel.tabs.map(\.id) == [tab.id])
        #expect(viewModel.tabs.first?.session === session)
        #expect(session.terminateCount == 0)
        #expect(viewModel.terminationPrompter.prompt == nil)
    }

    @Test func terminateClosesTheTabAndEndsTheSessionOnce() async throws {
        let (viewModel, tab, session) = try await firstTab(.running(processNames: Self.busyNames))
        let request = viewModel.requestCloseTab(id: tab.id)
        #expect(await Poll.until { viewModel.terminationPrompter.prompt != nil })
        viewModel.terminationPrompter.answer(true)
        await request.value
        #expect(viewModel.tabs.isEmpty)
        #expect(session.terminateCount == 1)
    }

    @Test func commandWOnABusyTabAsksFirst() async throws {
        let (viewModel, tab, session) = try await firstTab(.running(processNames: Self.busyNames))
        viewModel.newTab()
        viewModel.select(id: tab.id)
        let request = viewModel.requestCloseSelectedTab()
        #expect(await Poll.until { viewModel.terminationPrompter.prompt?.scope == .tab })
        viewModel.terminationPrompter.answer(false)
        await request?.value
        #expect(viewModel.tabs.count == 2)
        #expect(session.terminateCount == 0)

        let confirmed = viewModel.requestCloseSelectedTab()
        #expect(await Poll.until { viewModel.terminationPrompter.prompt != nil })
        viewModel.terminationPrompter.answer(true)
        await confirmed?.value
        #expect(viewModel.tabs.count == 1)
        #expect(!viewModel.tabs.contains { $0.id == tab.id })
        #expect(session.terminateCount == 1)
    }

    @Test func commandWOnAnIdleTabClosesWithoutAsking() async throws {
        let (viewModel, _, session) = try await firstTab()
        await viewModel.requestCloseSelectedTab()?.value
        #expect(viewModel.tabs.isEmpty)
        #expect(viewModel.terminationPrompter.prompt == nil)
        #expect(session.terminateCount == 1)
    }

    @Test func busyTabsListsOnlyBusyRunningTabsInOrder() async throws {
        let (viewModel, first, _) = try await firstTab(.running(processNames: ["vim"]))
        viewModel.newTab()
        viewModel.newTab()
        let sessions = fixture.sessionProvider.sessions
        sessions[2].foregroundActivityResult = .running(processNames: [])
        sessions[1].simulateExit(.exited(0))
        let busy = await viewModel.busyTabs()
        #expect(busy.map(\.tabID) == [first.id, viewModel.tabs[2].id])
        #expect(busy.map(\.processNames) == [["vim"], []])
        #expect(sessions[1].foregroundProbeCount == 0)
        #expect(viewModel.hasRunningSessions)
        #expect(await viewModel.busyTabs([viewModel.tabs[1].id]).isEmpty)
    }
}
