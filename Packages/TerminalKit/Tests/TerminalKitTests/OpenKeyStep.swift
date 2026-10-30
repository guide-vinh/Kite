/// One input event in an OpenKey-style typing sequence.
///
/// OpenKey (Telex, `CodeTable = 0`, `SendKeyStepByStep = 0`) lets plain letters through as physical key events and,
/// to change what is on screen, swallows the key and posts N × Backspace (virtual key 51) followed by ONE keyboard
/// event whose Unicode string is the replacement (virtual key 0). With `FixRecommendBrowser` it first posts U+202F
/// and one extra Backspace.
enum OpenKeyStep: Equatable, Sendable {
    /// A key the user pressed that reaches the app unchanged (its real virtual key code).
    case physical(String, keyCode: UInt16)
    /// OpenKey's synthetic Unicode-string event.
    case synthetic(String)
    /// OpenKey's synthetic Backspaces.
    case backspace(Int)

    /// The bytes a correct terminal sends for this step in a mode where text is plain UTF-8.
    var expectedBytes: [UInt8] {
        switch self {
        case let .physical(text, _), let .synthetic(text):
            Array(text.utf8)
        case let .backspace(count):
            Array(repeating: LineEditorEcho.delete, count: count)
        }
    }

    static let narrowNoBreakSpace = "\u{202F}"

    /// The FixRecommendBrowser form of a replacement: U+202F, then one more Backspace than needed.
    static func replacement(deleting count: Int, with text: String, fixBrowser: Bool) -> [OpenKeyStep] {
        if fixBrowser {
            return [.synthetic(narrowNoBreakSpace), .backspace(count + 1), .synthetic(text)]
        }
        return [.backspace(count), .synthetic(text)]
    }
}
