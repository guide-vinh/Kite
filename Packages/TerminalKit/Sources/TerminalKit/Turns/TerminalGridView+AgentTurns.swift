import AppKit
import TerminalCore

/// Previous / Next Agent Turn on Kite's own terminal view (G7, FR-TERM-104): the view scrolls so the turn's row is
/// its top row (clamped at the live bottom), and the row cue (`TerminalTurnCueView`) shows which row it is. Nothing is
/// sent to the program and the first responder is left alone, so the terminal keeps the keyboard focus.
extension TerminalGridView {
    /// Adds the (hidden) cue below the new-output pill; called from `init`.
    func installTurnCue() {
        turnCueView.reduceMotion = reduceMotion
        addSubview(turnCueView, positioned: .below, relativeTo: newOutputPill)
    }

    /// Jumps to the previous (`older`) or next agent turn (`TerminalAgentTurns.target`); `false`, and nothing moves,
    /// when there is none that way or the alternate screen is shown.
    func jumpToAgentTurn(older: Bool) -> Bool {
        let screen = engine.snapshot()
        guard !screen.isAlternateScreenActive else {
            return false
        }
        viewport.update(TerminalLineNumbers(screen: screen))
        let lines = screen.agentTurnLines()
        let origin = agentTurnJumpOrigin(lines: lines)
        guard let target = TerminalAgentTurns.target(from: origin, older: older, in: lines) else {
            return false
        }
        scrollViewport(toTopLine: target)
        agentTurnJump = TerminalAgentTurnJump(turnLine: target, topLine: viewport.topLine)
        turnCueView.show(line: target, rowRect: turnCueRect(forLine: target) ?? .zero)
        placeTurnCue()
        return true
    }

    /// Whether the normal screen or its scrollback holds an agent turn.
    var hasAgentTurns: Bool {
        !engine.agentTurnLines.isEmpty
    }

    /// The absolute line of the turn the cue shows; `nil` while it is hidden (tests).
    var shownTurnCueLine: Int? {
        turnCueView.isHidden ? nil : turnCueView.line
    }

    /// The cue's frame in the view (tests and renders).
    var turnCueFrame: CGRect {
        turnCueView.frame
    }

    /// Keeps the shown cue on its row after a scroll, a frame or a resize; hides it once the row left the view.
    func placeTurnCue() {
        guard let line = turnCueView.line else {
            return
        }
        turnCueView.place(rowRect: turnCueRect(forLine: line))
    }

    /// The rect of absolute `line`'s row across the view, or `nil` when it is not in view.
    func turnCueRect(forLine line: Int) -> CGRect? {
        let row = line - viewport.topLine
        guard (0 ..< viewport.lines.rows).contains(row) else {
            return nil
        }
        let height = renderer.metrics.cellHeight
        return CGRect(x: 0, y: CGFloat(row) * height, width: bounds.width, height: height)
    }

    /// Steps from the last jump's turn while the view stayed where that jump put it, else from the view.
    private func agentTurnJumpOrigin(lines: [Int]) -> TerminalAgentTurns.Origin {
        if let jump = agentTurnJump, jump.topLine == viewport.topLine, lines.contains(jump.turnLine) {
            return .chained(turnLine: jump.turnLine)
        }
        return .view(topLine: viewport.topLine, rows: viewport.lines.rows)
    }
}
