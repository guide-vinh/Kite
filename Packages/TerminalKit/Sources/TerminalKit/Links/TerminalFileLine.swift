/// Where in a file a ⌘-clicked `file://` link points (brief T12w B2): a 1-based line and, optionally, a 1-based
/// column. Taken only from the link's URI fragment (`fileLine(fromFragment:)`).
public struct TerminalFileLine: Sendable, Equatable {
    /// 1-based line number.
    public let line: Int
    /// 1-based column, or `nil` when the link names only a line.
    public let column: Int?

    public init(line: Int, column: Int? = nil) {
        self.line = line
        self.column = column
    }

    /// Parses a URI fragment (without the `#`). Accepted: `L12`, `12`, `L12:3`, `12:3`, `L12C3` (`L` and `C` in any
    /// case; positive decimal integers, ASCII digits only). Anything else → `nil` (the file still opens, at no line).
    static func fileLine(fromFragment fragment: String?) -> TerminalFileLine? {
        guard let fragment else {
            return nil
        }
        var rest = Substring(fragment)
        let hasLinePrefix = rest.first == "L" || rest.first == "l"
        if hasLinePrefix {
            rest = rest.dropFirst()
        }
        guard let line = takeNumber(&rest) else {
            return nil
        }
        guard let separator = rest.first else {
            return TerminalFileLine(line: line)
        }
        let isColumnLetter = separator == "C" || separator == "c"
        guard separator == ":" || (hasLinePrefix && isColumnLetter) else {
            return nil
        }
        rest = rest.dropFirst()
        guard let column = takeNumber(&rest), rest.isEmpty else {
            return nil
        }
        return TerminalFileLine(line: line, column: column)
    }

    /// A `:line` or `:line:col` ending a `file://` link's path (step 50 X4b, FR-TERM-55: `file:///p/a.swift:12`): the
    /// path without it and the target. `nil` when the last path component does not end that way, or nothing of the
    /// file name would be left. Pure; the caller prefers a file whose name really ends that way.
    static func splitLineSuffix(of path: String) -> (path: String, line: TerminalFileLine)? {
        guard let last = trailingNumber(of: Substring(path)) else {
            return nil
        }
        if let first = trailingNumber(of: last.rest), isFileName(first.rest) {
            return (String(first.rest), TerminalFileLine(line: first.value, column: last.value))
        }
        guard isFileName(last.rest) else {
            return nil
        }
        return (String(last.rest), TerminalFileLine(line: last.value))
    }

    /// `text` ending in `:` and positive ASCII digits: their value and what comes before the `:`.
    private static func trailingNumber(of text: Substring) -> (value: Int, rest: Substring)? {
        let digits = text.reversed().prefix { $0.isASCII && $0.isWholeNumber }
        let rest = text.dropLast(digits.count)
        guard !digits.isEmpty, rest.last == suffixSeparator, let value = Int(String(digits.reversed())), value > 0
        else {
            return nil
        }
        return (value, rest.dropLast())
    }

    /// True when `path` still ends in a file name (not empty, not a `/`).
    private static func isFileName(_ path: Substring) -> Bool {
        guard let last = path.last else {
            return false
        }
        return last != pathSeparator
    }

    private static let suffixSeparator: Character = ":"
    private static let pathSeparator: Character = "/"

    /// Removes the leading ASCII digits of `text` and returns their positive value; `nil` when there are none, the
    /// value is 0 or it does not fit an `Int`.
    private static func takeNumber(_ text: inout Substring) -> Int? {
        let digits = text.prefix { $0.isASCII && $0.isWholeNumber }
        guard !digits.isEmpty, let value = Int(digits), value > 0 else {
            return nil
        }
        text = text.dropFirst(digits.count)
        return value
    }
}
