/// The two code font sizes, in points: the editor's and the terminal's (View > Bigger / Smaller move them together,
/// see `CodeFontZoom`).
struct CodeFontSizes: Equatable, Sendable {
    var editor: Double
    var terminal: Double
}
