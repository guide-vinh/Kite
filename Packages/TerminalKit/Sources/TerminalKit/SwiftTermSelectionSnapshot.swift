import SwiftTerm

/// What the user selected on the SwiftTerm view, as last checked (brief SEL1): its ends in SwiftTerm's absolute buffer
/// rows, its text, the buffer it is on and that buffer's count of lines dropped off the top of a full scrollback.
/// Output keeps a selection while its text is unchanged; dropped lines shift every absolute row up, so the ends move
/// with them (`ends(afterLinesTrimmed:)`).
struct SwiftTermSelectionSnapshot: Equatable {
    let start: Position
    let end: Position
    let text: String
    let linesTrimmed: Int
    let buffer: ObjectIdentifier

    /// The ends once the buffer has dropped `trimmed` lines in all (this snapshot saw `linesTrimmed`); `nil` when the
    /// selection's first line was dropped, so its text has left the buffer.
    func ends(afterLinesTrimmed trimmed: Int) -> (start: Position, end: Position)? {
        let shift = trimmed - linesTrimmed
        let start = Position(col: start.col, row: start.row - shift)
        let end = Position(col: end.col, row: end.row - shift)
        guard start.row >= 0, end.row >= 0 else {
            return nil
        }
        return (start, end)
    }
}
