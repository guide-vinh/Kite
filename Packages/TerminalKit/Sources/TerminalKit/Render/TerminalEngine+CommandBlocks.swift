import TerminalCore

/// Command blocks on the engine (brief 49 Peer 4): Clear Terminal under the lock, like a resize, so the view takes the
/// cleared screen as its next frame.
extension TerminalEngine {
    /// Clears the scrollback and the screen, keeping the current prompt line at the top
    /// (`TerminalEmulator.clearTerminal()`); calls the change hook. Nothing is written to the PTY.
    func clearTerminal() {
        let hook: (@Sendable () -> Void)? = withState { state in
            state.update { $0.clearTerminal() } ? state.onChange : nil
        }
        hook?()
    }

    /// Whether the normal screen or its scrollback holds a prompt mark.
    var hasPromptMarks: Bool {
        withState { !$0.emulator.screen.shellPromptRecords().isEmpty }
    }
}
