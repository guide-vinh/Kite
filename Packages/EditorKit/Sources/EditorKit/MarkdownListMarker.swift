/// A list item's marker at the start of a line: `-`, `*` or `+`, or 1–9 digits then `.` or `)`, then at least one
/// space (or the line's end).
struct MarkdownListMarker: Equatable {
    /// Most digits of an ordered marker (CommonMark).
    static let maxDigits = 9
    /// Spaces after the marker that still belong to it; with more, the content is indented code and one counts.
    static let maxMarkerSpaces = 4

    let isOrdered: Bool
    /// The bullet character, or an ordered marker's delimiter (`.` or `)`): items of one list share it.
    let symbol: Character
    let number: Int
    /// Columns before the marker.
    let indent: Int
    /// The column where the item's content starts: continuation lines indented this far belong to the item.
    let contentIndent: Int
    /// The rest of the first line, after the marker and its spaces.
    let content: String

    init?(line: String) {
        let indent = MarkdownLine.indentation(line)
        guard indent < MarkdownLine.codeIndent else {
            return nil
        }
        let trimmed = line.dropFirst(indent)
        guard let (isOrdered, symbol, number, width) = Self.marker(in: trimmed) else {
            return nil
        }
        let afterMarker = trimmed.dropFirst(width)
        guard afterMarker.isEmpty || afterMarker.first == " " else {
            return nil
        }
        let spaces = afterMarker.prefix { $0 == " " }.count
        let usedSpaces = afterMarker.allSatisfy { $0 == " " } || spaces > Self.maxMarkerSpaces ? 1 : spaces
        self.isOrdered = isOrdered
        self.symbol = symbol
        self.number = number
        self.indent = indent
        contentIndent = indent + width + usedSpaces
        content = String(afterMarker.dropFirst(min(usedSpaces, afterMarker.count)))
    }

    /// Whether `other` starts another item of the same list (the same kind and symbol).
    func continuesList(_ other: Self) -> Bool {
        isOrdered == other.isOrdered && symbol == other.symbol
    }

    /// An item may interrupt a paragraph only with content, and an ordered one only when it starts at 1.
    var canInterruptParagraph: Bool {
        !MarkdownLine.isBlank(content) && (!isOrdered || number == 1)
    }

    private static func marker(
        in text: Substring
    ) -> (isOrdered: Bool, symbol: Character, number: Int, width: Int)? {
        guard let first = text.first else {
            return nil
        }
        if "-*+".contains(first) {
            return (false, first, 1, 1)
        }
        let digits = text.prefix { $0.isASCII && $0.isNumber }
        guard (1 ... maxDigits).contains(digits.count), let number = Int(digits) else {
            return nil
        }
        let delimiter = text.dropFirst(digits.count).first
        guard let delimiter, delimiter == "." || delimiter == ")" else {
            return nil
        }
        return (true, delimiter, number, digits.count + 1)
    }
}
