import CoreKit
import TerminalCore

/// Command blocks and Clear Terminal on Kite's own terminal (brief 49 Peer 4, FR-TERM-22/23/27). All of it acts on the
/// view and the engine; nothing is written to the PTY.
public extension KiteTerminalSession {
    var hasPromptMarks: Bool {
        engine.hasPromptMarks
    }

    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool {
        gridView.jumpToPrompt(older: direction == .previous)
    }

    func lastCommandOutput() -> String? {
        gridView.lastCommandOutput()
    }

    func selectLastCommandOutput() -> Bool {
        gridView.selectLastCommandOutputRows()
    }

    func clearScrollback() {
        gridView.clearTerminal()
    }

    func copyCleanSelection() -> Bool {
        gridView.copyCleanSelection()
    }

    var canMoveViewport: Bool {
        gridView.canMoveViewport
    }

    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        gridView.moveViewport(move)
    }
}
