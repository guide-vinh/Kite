import EditorKit

/// One line of the Find in Files preview: its 1-based number, its text (without the line break) and its syntax tokens
/// (UTF-16 ranges into `text`; empty when the file is not highlighted).
struct FindPreviewLine: Equatable, Sendable, Identifiable {
    let number: Int
    let text: String
    let tokens: [SyntaxToken]

    var id: Int {
        number
    }
}
