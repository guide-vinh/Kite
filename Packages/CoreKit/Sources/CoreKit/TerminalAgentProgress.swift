/// One OSC 9;4 progress report (`ESC ] 9 ; 4 ; state [; value] BEL/ST`, the ConEmu and Windows Terminal sequence that
/// Claude Code and other agents send while they work). `percent` is clamped to 0…100; `nil` when the program sent no
/// value.
public enum TerminalAgentProgress: Sendable, Equatable {
    /// State 0: the progress is gone (the work ended).
    case remove
    /// State 1: a known amount of the work is done.
    case set(percent: Int?)
    /// State 2: the work hit an error and is still shown.
    case error(percent: Int?)
    /// State 3: working, amount unknown.
    case indeterminate
    /// State 4: paused or warning, still shown.
    case warning(percent: Int?)
}
