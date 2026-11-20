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

    /// The failed prompts whose prompt line is in `promptLines` (the rows in view), read under the lock from the
    /// screen's mark index without a snapshot (brief 49 fix round 2, S1); `nil` while the alternate screen is shown.
    func failedPrompts(promptLines: Range<Int>) -> [TerminalFailedPrompt]? {
        withState { state in
            let screen = state.emulator.screen
            guard !screen.isAlternateScreenActive else {
                return nil
            }
            return TerminalCommandBlocks.failedPrompts(in: screen.shellPromptRecords(promptLines: promptLines))
        }
    }

    /// Whether the alternate screen is shown (KX-03: the scrollback keys are off then), read under the lock.
    var isAlternateScreenActive: Bool {
        withState { $0.emulator.screen.isAlternateScreenActive }
    }

    /// Whether the normal screen or its scrollback holds a prompt mark.
    var hasPromptMarks: Bool {
        withState { !$0.emulator.screen.shellPromptRecords().isEmpty }
    }
}
