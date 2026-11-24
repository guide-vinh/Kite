/// Shared scanning helpers of the build problem line parsers. Every helper walks the line once (no regular
/// expressions, no backtracking), so a line costs time linear in its length.
enum DiagnosticText {
    /// A printed location: the path as printed, a 1-based line and an optional 1-based column.
    typealias Location = (path: String, line: Int, column: Int?)

    /// Longer digit runs are no line or column number (and would overflow `Int` long before).
    private static let maxNumberDigits = 9
    private static let colon: Character = ":"

    /// Calls `accept` with the text before and after each occurrence of `separator`, left to right, and returns the
    /// first non-`nil` answer.
    static func firstMatch<T>(
        of separator: String, in line: Substring, _ accept: (_ before: Substring, _ after: Substring) -> T?
    ) -> T? {
        guard let first = separator.first else { return nil }
        var index = line.startIndex
        while index < line.endIndex {
            if line[index] == first, line[index...].hasPrefix(separator) {
                let after = line.index(index, offsetBy: separator.count)
                if let answer = accept(line[..<index], line[after...]) {
                    return answer
                }
            }
            index = line.index(after: index)
        }
        return nil
    }

    /// Parses `path:line` or `path:line:col` filling all of `text` (a path may hold spaces, colons and unicode).
    static func location(_ text: Substring, requireColumn: Bool) -> Location? {
        guard let last = trailingNumber(text) else { return nil }
        if let middle = trailingNumber(last.rest), isPath(middle.rest) {
            return middle.value >= 1 ? (String(middle.rest), middle.value, column(last.value)) : nil
        }
        guard !requireColumn, isPath(last.rest), last.value >= 1 else { return nil }
        return (String(last.rest), last.value, nil)
    }

    /// A positive number filling all of `text`.
    static func number(_ text: Substring) -> Int? {
        guard !text.isEmpty, text.count <= maxNumberDigits, text.allSatisfy(\.isASCIIDigit) else { return nil }
        return Int(text)
    }

    /// `text` split at its last run of two or more spaces when what follows is one word (a rule id), else `nil`.
    static func trailingWord(_ text: Substring) -> (head: Substring, word: Substring)? {
        guard let lastSpace = text.lastIndex(of: " ") else { return nil }
        let word = text[text.index(after: lastSpace)...]
        var headEnd = lastSpace
        while headEnd > text.startIndex, text[text.index(before: headEnd)] == " " {
            headEnd = text.index(before: headEnd)
        }
        guard !word.isEmpty, lastSpace > headEnd, headEnd > text.startIndex else { return nil }
        return (text[..<headEnd], word)
    }

    /// Text with leading and trailing spaces and tabs removed.
    static func trimmed(_ text: Substring) -> Substring {
        let start = text.firstIndex { $0 != " " && $0 != "\t" } ?? text.endIndex
        let rest = text[start...]
        let end = rest.lastIndex { $0 != " " && $0 != "\t" }.map { rest.index(after: $0) } ?? start
        return text[start ..< end]
    }

    /// The digits at the end of `text` and the text before their `:`.
    private static func trailingNumber(_ text: Substring) -> (value: Int, rest: Substring)? {
        let digitsStart = text.lastIndex { !$0.isASCIIDigit }.map { text.index(after: $0) } ?? text.startIndex
        guard digitsStart > text.startIndex, let value = number(text[digitsStart...]) else { return nil }
        let colonIndex = text.index(before: digitsStart)
        guard text[colonIndex] == colon else { return nil }
        return (value, text[..<colonIndex])
    }

    private static func isPath(_ text: Substring) -> Bool {
        text.first.map { $0 != " " && $0 != "\t" } ?? false
    }

    private static func column(_ value: Int) -> Int? {
        value >= 1 ? value : nil
    }
}

private extension Character {
    var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}
