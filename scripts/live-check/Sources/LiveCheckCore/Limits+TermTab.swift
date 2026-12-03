import Foundation

/// Counts of the TERMTAB checks (`TT.*`).
public extension Limits {
    /// The loop's numbered lines: more than a screen, so line 1 is only in the scrollback at the end.
    static let termTabLoopLines = 600
    /// The loop line that must show before the first move (output is scrolling by then).
    static let termTabMoveAfterLine = 40
    /// `TT.restore`: the terminal tabs opened (the first moves to the editor area).
    static let termTabRestoreTabs = 2
}
