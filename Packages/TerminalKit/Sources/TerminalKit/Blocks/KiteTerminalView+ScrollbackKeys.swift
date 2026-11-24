import CoreKit
import SwiftTerm

/// The scrollback keys on the SwiftTerm view (KX-03), through SwiftTerm's public API only: `scrollUp(lines:)` /
/// `scrollDown(lines:)` page by `TerminalViewport.pageLines(rows:)` (as the Kite engine), `scroll(toPosition: 0)` goes
/// to the oldest line and `scroll(toPosition: 1)` back to live. SwiftTerm's own `pageUp()` / `pageDown()` are not used:
/// on the alternate screen they send `CSI 5 ~` / `CSI 6 ~` to the program. Each call sets SwiftTerm's user-scrolling
/// state, so a scrolled-up view stays put while output arrives. Nothing is written to the PTY.
extension KiteTerminalView {
    /// `false` while the alternate buffer is shown: it has no scrollback.
    var canMoveViewport: Bool {
        !getTerminal().isCurrentBufferAlternate
    }

    /// Moves the view; `false`, and nothing moves, on the alternate buffer or when the view is already there.
    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        let terminal = getTerminal()
        guard !terminal.isCurrentBufferAlternate else {
            return false
        }
        let top = terminal.getTopVisibleRow()
        let page = TerminalViewport.pageLines(rows: terminal.rows)
        switch move {
        case .pageUp: scrollUp(lines: page)
        case .pageDown: scrollDown(lines: page)
        case .top: scroll(toPosition: 0)
        case .bottom: scroll(toPosition: 1)
        }
        return terminal.getTopVisibleRow() != top
    }
}
