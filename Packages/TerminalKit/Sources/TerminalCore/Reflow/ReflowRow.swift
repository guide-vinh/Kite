import Foundation

/// One physical row produced by reflow (brief T13 items 4–6), before it becomes a grid row or a scrollback line.
struct ReflowRow: Sendable {
    /// The characters from column 0 on, each `ReflowCell.columns` wide; the rest of the row is default blanks.
    var cells: [ReflowCell] = []
    /// True when the logical line continues on the next row.
    var isSoftWrapped = false
    /// True when the last column was left as wrap padding because the next wide character did not fit there.
    var hasWrapPadding = false
    /// True when the row holds a cell before the end of its line's content (not only blanks kept for a cursor).
    var hasContent = false
    /// The logical line's shell marks, on its first row only (brief 49 Peer 1).
    var shellMarks = TerminalShellRowMarks()
}
