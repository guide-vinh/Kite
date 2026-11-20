import CoreKit

/// One tsc diagnostic line (FR-RUN-03), plain `path(line,col): error TSnnnn: message` or pretty
/// `path:line:col - error TSnnnn: message`.
enum TypeScriptDiagnosticLineParser {
    private static let plainSeparator = "): "
    private static let prettySeparator = " - "
    private static let codeSeparator = ": "
    private static let codePrefix = "TS"
    private static let openParenthesis: Character = "("
    private static let comma: Character = ","
    private static let severities: [(word: String, severity: BuildProblemSeverity)] = [
        ("error", .error), ("warning", .warning),
    ]

    static func problem(in line: Substring) -> BuildProblem? {
        plainProblem(in: line) ?? prettyProblem(in: line)
    }

    private static func plainProblem(in line: Substring) -> BuildProblem? {
        DiagnosticText.firstMatch(of: plainSeparator, in: line) { before, after in
            guard let open = before.lastIndex(of: openParenthesis) else { return nil }
            let path = before[..<open]
            let numbers = before[before.index(after: open)...].split(separator: comma, omittingEmptySubsequences: false)
            guard path.first.map({ $0 != " " }) == true, numbers.count == 2,
                  let lineNumber = DiagnosticText.number(numbers[0]), lineNumber >= 1,
                  let column = DiagnosticText.number(numbers[1])
            else { return nil }
            return tail(after, path: String(path), line: lineNumber, column: column >= 1 ? column : nil)
        }
    }

    private static func prettyProblem(in line: Substring) -> BuildProblem? {
        DiagnosticText.firstMatch(of: prettySeparator, in: line) { before, after in
            guard let location = DiagnosticText.location(before, requireColumn: true) else { return nil }
            return tail(after, path: location.path, line: location.line, column: location.column)
        }
    }

    /// Parses `error TSnnnn: message` after the location.
    private static func tail(_ text: Substring, path: String, line: Int, column: Int?) -> BuildProblem? {
        guard let marker = severities.first(where: { text.hasPrefix($0.word + " ") }) else { return nil }
        let rest = text.dropFirst(marker.word.count + 1)
        guard let codeEnd = rest.firstIndex(of: ":"), rest[codeEnd...].hasPrefix(codeSeparator) else { return nil }
        let code = rest[..<codeEnd]
        guard code.hasPrefix(codePrefix), DiagnosticText.number(code.dropFirst(codePrefix.count)) != nil else {
            return nil
        }
        let message = DiagnosticText.trimmed(rest[codeEnd...].dropFirst(codeSeparator.count))
        guard !message.isEmpty else { return nil }
        return BuildProblem(
            path: path, line: line, column: column, severity: marker.severity, message: String(message),
            code: String(code)
        )
    }
}
