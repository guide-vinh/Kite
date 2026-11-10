/// The opening line of a fenced code block: three or more backticks or tildes, at most three spaces in.
struct MarkdownFence: Equatable {
    /// "`" or "~".
    let character: Character
    let length: Int
    /// The opening fence's indentation: removed (at most) from every content line.
    let indent: Int
    /// The info string's first word (the language), if any.
    let language: String?

    /// The fence `line` opens, if any. A backtick fence's info string may not contain a backtick.
    init?(opening line: String) {
        let indent = MarkdownLine.indentation(line)
        guard indent < MarkdownLine.codeIndent else {
            return nil
        }
        let trimmed = line.dropFirst(indent)
        guard let first = trimmed.first, first == "`" || first == "~" else {
            return nil
        }
        let length = trimmed.prefix { $0 == first }.count
        let info = trimmed.dropFirst(length).trimmingWhitespace()
        guard length >= 3, first == "~" || !info.contains("`") else {
            return nil
        }
        character = first
        self.length = length
        self.indent = indent
        language = info.split(separator: " ").first.map(String.init)
    }

    /// Whether `line` closes this fence: the same character, at least as many, nothing else after.
    func isClosed(by line: String) -> Bool {
        guard MarkdownLine.indentation(line) < MarkdownLine.codeIndent else {
            return false
        }
        let trimmed = line.trimmingWhitespace()
        return trimmed.count >= length && trimmed.allSatisfy { $0 == character }
    }
}
