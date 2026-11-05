import Foundation

/// A style that applies from `start` (0-based column) up to the next run's start, or to the end of the line, in a
/// scrollback line. Holds the style value, not a table id, so scrollback never pins the style table.
struct TerminalStyleRun: Sendable, Equatable {
    /// First column of the run; columns are below `TerminalLimits.maxColumns`, so 16 bits are enough.
    var start: UInt16
    var style: TerminalStyle
}
