import CoreKit
import Foundation
import TerminalUI

/// The scrollback keys of the focused terminal (KX-03): ⌘PgUp / ⌘PgDn / ⌘Home / ⌘End move the view of the tab whose
/// terminal view has keyboard focus, never a tab behind another view. The session moves its own view; nothing is sent
/// to the program. The keyboard focus stays in the terminal.
extension TerminalTabsViewModel {
    /// What the menu's scrollback items can do now (observable: focus and the tab's `canMoveViewport`).
    var scrollbackAvailability: TerminalScrollbackAvailability {
        guard let tab = focusedTab, tab.session != nil else {
            return .noFocus
        }
        return tab.canMoveViewport ? .available : .alternateScreen
    }

    /// Moves the focused terminal's view; `false` when it did not move (already there, the alternate screen, or no
    /// focused terminal).
    @discardableResult
    func moveFocusedViewport(_ move: TerminalScrollbackMove) -> Bool {
        focusedTab?.surface.perform(.moveViewport(move)) ?? false
    }

    /// Keeps `tab.canMoveViewport` in step with `session` after each chunk of output (the alternate screen is entered
    /// and left only by output), after the callback set before (the agent state), which still runs first.
    func wireViewportMovability(of session: any TerminalSession, in tab: TerminalTab) {
        let sessionID = session.id
        let previous = session.onAgentSignal
        session.onAgentSignal = { [weak tab, weak session] signal in
            previous?(signal)
            guard signal == .output, let tab, let session else {
                return
            }
            tab.noteViewportMovable(session.canMoveViewport, sessionID: sessionID)
        }
    }
}
