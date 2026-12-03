import Foundation

/// Durations of the TERMTAB checks (`TT.*`).
public extension Timing {
    /// The loop's pause after each line (the `sleep` argument): 600 lines take about 15 s with the shell's overhead.
    static let termTabLoopPauseArgument = "0.02"
    /// The loop has printed its last line (its 600 pauses plus margin).
    static let termTabLoopWait: Duration = .seconds(60)
    /// ⌃⌘T moved the tab: the editor strip and the panel show it in its new place.
    static let termTabMoveWait: Duration = .seconds(8)
    /// After a relaunch the restored terminals are back in both strips.
    static let termTabRestoreWait: Duration = .seconds(20)
}
