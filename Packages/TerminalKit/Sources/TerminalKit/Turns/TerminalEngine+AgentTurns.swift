import TerminalCore

/// Agent turns on the engine (G7, FR-TERM-103), under the lock: the marks change no cell, so nothing is redrawn and
/// the change hook is not called.
extension TerminalEngine {
    /// Arms a turn at a submitted prompt (`TerminalScreen+AgentTurns`); false, and nothing armed, on the alternate
    /// screen.
    @discardableResult
    func armAgentTurn() -> Bool {
        withState { state in
            state.emulator.armAgentTurn()
            return state.emulator.screen.isAgentTurnArmed
        }
    }

    func confirmAgentTurn() {
        withState { $0.emulator.confirmAgentTurn() }
    }

    func closeAgentTurn() {
        withState { $0.emulator.closeAgentTurn() }
    }

    func cancelAgentTurn() {
        withState { $0.emulator.cancelAgentTurn() }
    }

    /// The absolute lines of the agent turns of the normal screen and its scrollback, oldest first.
    var agentTurnLines: [Int] {
        withState { $0.emulator.screen.agentTurnLines() }
    }
}
