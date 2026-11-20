import CoreKit
import TerminalCore

/// The scrollback keys on Kite's own terminal view (KX-03, `TerminalViewport+Move`): only the view moves, nothing is
/// written to the PTY. Scrolled up, the view keeps its top line while output arrives (`TerminalViewport.update`).
extension TerminalGridView {
    /// `false` while the alternate screen is shown: it has no scrollback. Read under the engine lock, without a
    /// snapshot (it is read after every chunk of output).
    var canMoveViewport: Bool {
        !engine.isAlternateScreenActive
    }

    /// Moves the view (from the engine's line numbers now, not the last frame's); `false`, and nothing moves, on the
    /// alternate screen or when the view is already there.
    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        let screen = engine.snapshot()
        guard !screen.isAlternateScreenActive else {
            return false
        }
        viewport.update(TerminalLineNumbers(screen: screen))
        var target = viewport
        guard target.move(move) else {
            return false
        }
        if target.isAtBottom {
            scrollViewportToBottom()
        } else {
            scrollViewport(by: target.scrollOffset - viewport.scrollOffset)
        }
        return true
    }
}
