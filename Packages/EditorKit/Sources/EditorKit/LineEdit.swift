import Foundation

/// One text replacement computed by `LineEditing` (pure): replace `range` of the current text with `replacement`,
/// then select `selection` (in the new text). Every range is in UTF-16 units, the text storage's unit.
struct LineEdit: Equatable, Sendable {
    let range: NSRange
    let replacement: String
    let selection: NSRange
}
