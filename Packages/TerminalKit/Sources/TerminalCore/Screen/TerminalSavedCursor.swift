import Foundation

/// What DECSC (`ESC 7`) and SCOSC (`CSI s`) save, per the VT510 manual's DECSC table: the cursor position, the
/// style, the character sets G0/G1 and the active set, the pending-wrap flag and DECOM. DECAWM is not saved.
/// Each screen (normal and alternate) has its own slot (TE-SCR-07).
///
/// The default value is what DECRC restores when nothing was saved: home, default style, ASCII charsets with G0
/// active, no pending wrap, DECOM off.
struct TerminalSavedCursor: Sendable, Equatable {
    /// Absolute position, 0-based (not relative to the scroll region).
    var position = TerminalCursorPosition(row: 0, column: 0)
    /// Interned style id (remapped when the style table is compacted).
    var styleID = TerminalCell.defaultStyleID
    var charsets = TerminalCharsets()
    var isWrapPending = false
    var originMode = false
}
