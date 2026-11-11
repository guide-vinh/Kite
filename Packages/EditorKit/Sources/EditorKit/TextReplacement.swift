import Foundation

/// One replacement of a multi-caret edit (`CaretEdit`): `range` of the text before the edit becomes `replacement`.
/// UTF-16 units, the text storage's unit.
struct TextReplacement: Equatable, Sendable {
    let range: NSRange
    let replacement: String

    /// The replacement's length in UTF-16 units.
    var replacementLength: Int {
        (replacement as NSString).length
    }
}
