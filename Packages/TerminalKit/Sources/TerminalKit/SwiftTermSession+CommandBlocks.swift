import CoreKit
import TerminalCore

/// Command blocks and Clear Terminal on the SwiftTerm engine (brief 49 Peer 4, FR-TERM-22/23/27), on the view
/// (`KiteTerminalView+CommandBlocks`, `+ClearTerminal`) over this session's prompt log. Nothing is written to the PTY.
public extension SwiftTermSession {
    var hasPromptMarks: Bool {
        !shellPromptRecords().isEmpty
    }

    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool {
        kiteView?.jumpToPrompt(older: direction == .previous) ?? false
    }

    /// G7: SwiftTerm keeps no agent-turn marks (its buffer lines have no room for Kite's marks, and keeping them by
    /// line number through its reflow would mean patching it); the menu items are disabled on this engine.
    var supportsAgentTurns: Bool {
        false
    }

    var hasAgentTurns: Bool {
        false
    }

    func jumpToAgentTurn(_: TerminalPromptDirection) -> Bool {
        false
    }

    func lastCommandOutput() -> String? {
        kiteView?.lastCommandOutput()
    }

    func selectLastCommandOutput() -> Bool {
        kiteView?.selectLastCommandOutputRows() ?? false
    }

    func clearScrollback() {
        kiteView?.clearTerminal()
    }

    func copyCleanSelection() -> Bool {
        kiteView?.copyCleanSelection() ?? false
    }

    var canMoveViewport: Bool {
        kiteView?.canMoveViewport ?? false
    }

    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        kiteView?.moveViewport(move) ?? false
    }
}

extension SwiftTermSession {
    /// The session's view, Kite's subclass (`terminalView` is typed `KiteTerminalView` since step 50; optional for the
    /// step 49 callers).
    var kiteView: KiteTerminalView? {
        terminalView
    }

    /// Gives the view this session's prompt records, only when shell integration was set up (the failure marks and
    /// the output items read nothing otherwise).
    func wireCommandBlocks(of view: KiteTerminalView, integrated: Bool) {
        guard integrated else {
            view.promptRecords = nil
            view.hasFinishedCommand = nil
            return
        }
        view.promptRecords = { [weak self] in
            self?.shellPromptRecords() ?? []
        }
        view.hasFinishedCommand = { [weak self] in
            self?.promptLog.hasFinishedCommand ?? false
        }
    }
}
