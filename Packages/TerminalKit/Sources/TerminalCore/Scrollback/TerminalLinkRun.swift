import Foundation

/// A link that applies from `start` (0-based column) up to the next run's start, or to the end of the line, in a
/// scrollback line; `nil` for cells without a link. Holds the link value, not a table id, so scrollback never pins
/// the link table (like `TerminalStyleRun`).
struct TerminalLinkRun: Sendable, Equatable {
    /// First column of the run; columns are below `TerminalLimits.maxColumns`, so 16 bits are enough.
    var start: UInt16
    var link: TerminalHyperlink?
}
