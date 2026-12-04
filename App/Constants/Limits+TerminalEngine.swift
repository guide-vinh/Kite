/// Limits of the Kite terminal settings (Settings > Terminal).
extension Limits {
    /// Lines added or removed by one click of the scrollback stepper. The range itself is
    /// `KiteTerminalOptions.scrollbackLineRange` (TerminalKit).
    static let scrollbackStepperStep = 1000
    /// The default scrollback length (Settings), 20,000 lines: the step 50 measurement put the first terminal engine at
    /// about 70 MB per tab there and 171 MB at 50,000 (DECISIONS 2026-11-16).
    static let defaultScrollbackLines = 20000
}
