import CoreKit
import Foundation
@testable import Kite
import Testing

/// Pins the whole wiring of a new tab's session (`TerminalTabsViewModel+Surface`): the surface's `onExit` first, then
/// the bell, the command recorder, the shell integration status, the agent state, the viewport and the secret prompt
/// set their callbacks in that order (each chaining the one set before), then the session is attached to its tab
/// (`onSessionAttached`), and only then started. Fake provider and fake session only.
@MainActor
struct TerminalWireSessionOrderTests {
    private let fixture = TerminalTestFixture()

    @Test func aNewTabWiresItsSessionInTheFixedOrderThenAttachesThenStarts() async throws {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel()
        viewModel.commandRecorder = CommandHistoryRecorder(store: nil, project: fixture.projectRoot) { true }
        let session = FakeTerminalSession()
        var events: [String] = []
        let isAttached: @MainActor () -> Bool = { viewModel.tabs.contains { $0.session === session } }
        session.onCallbackSet = { name in events.append("\(name) attached=\(isAttached())") }
        session.onStart = { events.append("start attached=\(isAttached())") }
        fixture.sessionProvider.queued = [session]

        await viewModel.activate()

        let wiring = [
            "onExit", // The surface: the tab's exit status.
            "onBell", "onUserInput", // +Bell.
            "onShellCommand", "onShellIntegrationStatusChange", // The command recorder.
            "onShellIntegrationStatusChange", // +CommandBlocks: the shell integration status.
            "onAgentSignal", "onBell", "onUserInput", "onShellCommand", "onExit", // +AgentState.
            "onAgentSignal", // +ScrollbackKeys: the viewport.
            "onUserInput", "onAgentSignal", "onExit", // +SecureInput: the secret prompt.
        ].map { "\($0) attached=false" }
        #expect(events == wiring + ["start attached=true"])
        #expect(session.startCount == 1)
    }
}
