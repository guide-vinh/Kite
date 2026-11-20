import CoreKit

/// `BuildProblemParsing` for swiftc, clang, gcc, tsc and eslint output (FR-RUN-03, FR-RUN-04). Pure
/// (`BuildOutputProblemParserTests`).
///
/// Each line is stripped of terminal escapes, then tried as a compiler, tsc, eslint unix, eslint compact line and,
/// under a stylish header, as an eslint stylish row. Lines that match nothing are ignored: a problem always has a
/// path. Lines longer than `maxLineBytes` are skipped; output past `maxInputBytes` is not parsed. Work per line is
/// linear in its length.
public struct BuildOutputProblemParser: BuildProblemParsing {
    /// eslint's stylish summary line (`✖ 3 problems (2 errors, 1 warning)`) ends the rows of a file.
    private static let stylishSummaryPrefix = "✖"
    /// eslint's stylish formatter prints each file header as an absolute path, so a header holds a separator.
    private static let pathSeparator: Character = "/"

    private let maxProblems: Int
    private let maxLineBytes: Int
    private let maxInputBytes: Int

    public init(
        maxProblems: Int = ProcessKitLimits.maxBuildProblems,
        maxLineBytes: Int = ProcessKitLimits.buildOutputMaxLineBytes,
        maxInputBytes: Int = ProcessKitLimits.buildOutputMaxBytes
    ) {
        self.maxProblems = maxProblems
        self.maxLineBytes = maxLineBytes
        self.maxInputBytes = maxInputBytes
    }

    public func report(for output: String) -> BuildProblemReport {
        var collector = BuildProblemCollector(cap: maxProblems)
        var stylishPath: String?
        for rawLine in output.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            // A line that ends past the cap, and every line after it, is not parsed.
            guard output.utf8.distance(from: output.startIndex, to: rawLine.endIndex) <= maxInputBytes else { break }
            guard rawLine.utf8.count <= maxLineBytes else {
                stylishPath = nil
                continue
            }
            let line = Substring(TerminalEscapeStripper.strip(rawLine))
            if let problem = Self.singleLineProblem(in: line) {
                collector.add(problem)
                stylishPath = nil
            } else if let path = stylishPath, let problem = ESLintLineParser.stylishProblem(in: line, path: path) {
                collector.add(problem)
            } else {
                stylishPath = Self.stylishHeader(line)
            }
        }
        return collector.report
    }

    private static func singleLineProblem(in line: Substring) -> BuildProblem? {
        CompilerDiagnosticLineParser.problem(in: line)
            ?? TypeScriptDiagnosticLineParser.problem(in: line)
            ?? ESLintLineParser.unixProblem(in: line)
            ?? ESLintLineParser.compactProblem(in: line)
    }

    /// A line that may name the file of the stylish rows below it: not indented, not the summary, and shaped like a
    /// path (holds a `/`), so tool chatter such as `npm ERR! code ELIFECYCLE` is never taken for a file.
    private static func stylishHeader(_ line: Substring) -> String? {
        let header = DiagnosticText.trimmed(line)
        guard let first = line.first, first != " ", first != "\t", header.contains(pathSeparator),
              !header.hasPrefix(stylishSummaryPrefix)
        else { return nil }
        return String(header)
    }
}
