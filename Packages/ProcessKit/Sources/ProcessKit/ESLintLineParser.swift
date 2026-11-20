import CoreKit

/// eslint output lines (FR-RUN-03): the `unix` and `compact` formats, and the rows of the default `stylish` format,
/// whose path is the header line above them (kept by `BuildOutputProblemParser`).
enum ESLintLineParser {
    private static let unixSeparator = ": "
    private static let unixTagOpen = " ["
    private static let unixTagClose: Character = "]"
    private static let unixRuleSeparator: Character = "/"
    private static let compactSeparator = ": line "
    private static let compactColumn = ", col "
    private static let compactSeverityEnd = " - "
    private static let ruleOpen = " ("
    private static let ruleClose: Character = ")"
    private static let stylishIndent: Set<Character> = [" ", "\t"]
    /// Characters of an eslint rule id (`no-unused-vars`, `@scope/plugin/rule`).
    private static let ruleCharacters = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_/@.")
    private static let severities: [(word: String, severity: BuildProblemSeverity)] = [
        ("error", .error), ("warning", .warning),
    ]

    /// `path:line:col: message [Error/rule]`.
    static func unixProblem(in line: Substring) -> BuildProblem? {
        guard line.last == unixTagClose, let tagStart = lastRange(of: unixTagOpen, in: line) else { return nil }
        let tag = line[tagStart.upperBound ..< line.index(before: line.endIndex)]
        let severityWord = tag.split(separator: unixRuleSeparator, maxSplits: 1).first ?? tag
        guard let severity = severity(String(severityWord).lowercased()) else { return nil }
        let rule = tag.dropFirst(severityWord.count + 1)
        return DiagnosticText.firstMatch(of: unixSeparator, in: line[..<tagStart.lowerBound]) { before, after in
            guard let location = DiagnosticText.location(before, requireColumn: true) else { return nil }
            let message = DiagnosticText.trimmed(after)
            guard !message.isEmpty else { return nil }
            return BuildProblem(
                path: location.path, line: location.line, column: location.column, severity: severity,
                message: String(message), code: rule.isEmpty ? nil : String(rule)
            )
        }
    }

    /// `path: line N, col M, Error - message (rule)`.
    static func compactProblem(in line: Substring) -> BuildProblem? {
        DiagnosticText.firstMatch(of: compactSeparator, in: line) { path, after in
            guard path.first.map({ !stylishIndent.contains($0) }) == true,
                  let columnRange = firstRange(of: compactColumn, in: after),
                  let lineNumber = DiagnosticText.number(after[..<columnRange.lowerBound]), lineNumber >= 1
            else { return nil }
            let rest = after[columnRange.upperBound...]
            let fields = rest.split(separator: ",", maxSplits: 1)
            guard fields.count == 2, let column = DiagnosticText.number(fields[0]),
                  let severityEnd = firstRange(of: compactSeverityEnd, in: fields[1]),
                  let severity = severity(DiagnosticText.trimmed(fields[1][..<severityEnd.lowerBound]).lowercased())
            else { return nil }
            let (message, rule) = splitRule(DiagnosticText.trimmed(fields[1][severityEnd.upperBound...]))
            guard !message.isEmpty else { return nil }
            return BuildProblem(
                path: String(path), line: lineNumber, column: column >= 1 ? column : nil, severity: severity,
                message: String(message), code: rule.map(String.init)
            )
        }
    }

    /// An indented stylish row `  line:col  error|warning  message  rule-id` for the file named by `path`.
    static func stylishProblem(in line: Substring, path: String) -> BuildProblem? {
        guard let first = line.first, stylishIndent.contains(first) else { return nil }
        let fields = DiagnosticText.trimmed(line)
        guard let locationEnd = fields.firstIndex(where: { stylishIndent.contains($0) }) else { return nil }
        let numbers = fields[..<locationEnd].split(separator: ":", omittingEmptySubsequences: false)
        guard numbers.count == 2, let lineNumber = DiagnosticText.number(numbers[0]), lineNumber >= 1,
              let column = DiagnosticText.number(numbers[1])
        else { return nil }
        let rest = DiagnosticText.trimmed(fields[locationEnd...])
        guard let marker = severities.first(where: { rest.hasPrefix($0.word) }) else { return nil }
        let afterWord = rest.dropFirst(marker.word.count)
        guard let gap = afterWord.first, stylishIndent.contains(gap) else { return nil }
        let body = DiagnosticText.trimmed(afterWord)
        let split = DiagnosticText.trailingWord(body).flatMap { isRule($0.word) ? $0 : nil }
        let message = split.map(\.head) ?? body
        guard !message.isEmpty else { return nil }
        return BuildProblem(
            path: path, line: lineNumber, column: column >= 1 ? column : nil, severity: marker.severity,
            message: String(message), code: split.map { String($0.word) }
        )
    }

    private static func severity(_ word: String) -> BuildProblemSeverity? {
        severities.first { $0.word == word }?.severity
    }

    /// `message (rule)` split into its parts when the parenthesised tail is a rule id.
    private static func splitRule(_ text: Substring) -> (Substring, Substring?) {
        guard text.last == ruleClose, let open = lastRange(of: ruleOpen, in: text) else { return (text, nil) }
        let rule = text[open.upperBound ..< text.index(before: text.endIndex)]
        guard isRule(rule) else { return (text, nil) }
        return (DiagnosticText.trimmed(text[..<open.lowerBound]), rule)
    }

    private static func isRule(_ text: Substring) -> Bool {
        !text.isEmpty && text.allSatisfy(ruleCharacters.contains)
    }

    private static func firstRange(of needle: String, in text: Substring) -> Range<Substring.Index>? {
        DiagnosticText.firstMatch(of: needle, in: text) { before, after in before.endIndex ..< after.startIndex }
    }

    /// The last occurrence of `needle`, found scanning backwards once.
    private static func lastRange(of needle: String, in text: Substring) -> Range<Substring.Index>? {
        var index = text.endIndex
        while index > text.startIndex {
            index = text.index(before: index)
            if text[index...].hasPrefix(needle) {
                return index ..< text.index(index, offsetBy: needle.count)
            }
        }
        return nil
    }
}
