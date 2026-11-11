/// A multi-caret edit computed by `CaretEditing` (pure): the replacements, ascending and not overlapping, in the text
/// before the edit, and the carets after it. The text view applies all replacements as ONE undo step.
struct CaretEdit: Equatable, Sendable {
    let replacements: [TextReplacement]
    let carets: CaretSet
}
