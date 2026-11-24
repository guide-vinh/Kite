import CoreKit

/// One swiftc / clang / gcc diagnostic line: `path:line[:col]: (fatal error|error|warning|note|remark): message`
/// (FR-RUN-03). The first `: <severity>: ` whose text before it is a location wins.
enum CompilerDiagnosticLineParser {
    private static let separator = ": "
    private static let severities: [(word: String, severity: BuildProblemSeverity)] = [
        ("fatal error", .error), ("error", .error), ("warning", .warning), ("note", .note), ("remark", .note),
    ]

    static func problem(in line: Substring) -> BuildProblem? {
        DiagnosticText.firstMatch(of: separator, in: line) { before, after in
            guard let marker = severities.first(where: { after.hasPrefix($0.word + separator) }),
                  let location = DiagnosticText.location(before, requireColumn: false)
            else { return nil }
            let message = DiagnosticText.trimmed(after.dropFirst(marker.word.count + separator.count))
            guard !message.isEmpty else { return nil }
            return BuildProblem(
                path: location.path, line: location.line, column: location.column,
                severity: marker.severity, message: String(message)
            )
        }
    }
}
