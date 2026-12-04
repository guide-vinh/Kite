import CoreKit
import Foundation
import TerminalUI

/// Previous / Next Agent Turn of the focused terminal (G7, FR-TERM-104): acts on the tab whose terminal view has
/// keyboard focus, never on a tab behind another view, and leaves the focus where it is. The session does the work;
/// nothing is sent to the program.
extension TerminalTabsViewModel {
    /// What the menu's agent-turn items can do now.
    var agentTurnAvailability: TerminalAgentTurnAvailability {
        guard let session = focusedTab?.session else {
            return .noFocus
        }
        return session.supportsAgentTurns ? .available : .sessionKeepsNoTurns
    }

    /// ⌥⌘↑ / ⌥⌘↓: the focused terminal scrolls to the previous / next agent turn; `false` when it did not (no turn
    /// that way, the alternate screen, a session without agent-turn marks, or no focused terminal).
    @discardableResult
    func jumpToAgentTurn(_ direction: TerminalPromptDirection) -> Bool {
        focusedTab?.surface.perform(.jumpToAgentTurn(direction)) ?? false
    }
}
