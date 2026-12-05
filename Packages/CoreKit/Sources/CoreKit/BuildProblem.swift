/// One problem printed by a compiler or linter.
public struct BuildProblem: Sendable, Equatable, Hashable, Codable {
    /// The path exactly as printed (relative or absolute); resolving it against the disk is the caller's job.
    public let path: String
    /// 1-based line.
    public let line: Int
    /// 1-based column, when the tool printed one.
    public let column: Int?
    public let severity: BuildProblemSeverity
    public let message: String
    /// A tool code such as `TS2322` or an eslint rule id.
    public let code: String?

    public init(
        path: String, line: Int, column: Int?, severity: BuildProblemSeverity, message: String, code: String? = nil
    ) {
        self.path = path
        self.line = line
        self.column = column
        self.severity = severity
        self.message = message
        self.code = code
    }
}
