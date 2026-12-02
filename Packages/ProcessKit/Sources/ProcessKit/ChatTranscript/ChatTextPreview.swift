import Foundation

/// The start of a long text, capped by lines and characters (tool result previews). Pure.
struct ChatTextPreview: Equatable {
    let text: String
    /// True when the text was longer than the preview.
    let isTruncated: Bool

    static let ellipsis = "…"

    init(_ text: String, maxLines: Int, maxCharacters: Int) {
        var lines = 0
        var end = text.startIndex
        var index = text.startIndex
        while index < text.endIndex, lines < maxLines {
            let lineEnd = text[index...].firstIndex(where: \.isNewline) ?? text.endIndex
            end = lineEnd
            lines += 1
            index = lineEnd < text.endIndex ? text.index(after: lineEnd) : lineEnd
        }
        let byLines = String(text[..<end])
        let capped = Self.capped(byLines, maxCharacters: maxCharacters)
        self.text = capped
        isTruncated = capped != text
    }

    /// `text`, or its first `maxCharacters` characters followed by an ellipsis.
    static func capped(_ text: String, maxCharacters: Int) -> String {
        guard text.count > maxCharacters else {
            return text
        }
        return String(text.prefix(maxCharacters)) + ellipsis
    }
}
