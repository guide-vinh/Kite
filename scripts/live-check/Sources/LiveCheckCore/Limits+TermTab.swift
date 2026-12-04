import Foundation

/// Counts of the TERMTAB checks (`TT.*`).
public extension Limits {
    /// The loop's numbered lines: more than a screen, so line 1 is only in the scrollback at the end.
    static let termTabLoopLines = 600
    /// The loop line that must show before the first move (output is scrolling by then).
    static let termTabMoveAfterLine = 40
    /// `TT.restore`: the terminal tabs opened (all shown as editor tabs before the relaunch).
    static let termTabRestoreTabs = 2
    /// `TT.restore`: the restored terminal's first lines with text quoted in the verdict.
    static let termTabRestoreShownLines = 6
}
