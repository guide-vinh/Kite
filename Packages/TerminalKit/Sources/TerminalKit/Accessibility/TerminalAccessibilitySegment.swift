/// One character of a row in the accessibility text (brief T15): the cells it covers and where its scalars sit in
/// the line, in UTF-16 code units. A wide character covers two columns; a cluster (base + combining marks, a ZWJ
/// sequence) is one segment whose scalars are kept whole.
struct TerminalAccessibilitySegment: Sendable, Equatable {
    /// The head column.
    let column: Int
    /// The column after the character (exclusive).
    let endColumn: Int
    /// UTF-16 offset of the character from the start of its line.
    let offset: Int
    /// UTF-16 length of the character.
    let length: Int

    /// The offset after the character, from the start of its line.
    var endOffset: Int {
        offset + length
    }
}
