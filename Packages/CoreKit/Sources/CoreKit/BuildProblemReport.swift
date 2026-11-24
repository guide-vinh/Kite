/// The problems found in one command's output.
public struct BuildProblemReport: Sendable, Equatable {
    /// Distinct problems in output order, at most the parser's cap.
    public let problems: [BuildProblem]
    /// Distinct problems found beyond the cap and not listed.
    public let omittedCount: Int

    public init(problems: [BuildProblem], omittedCount: Int) {
        self.problems = problems
        self.omittedCount = omittedCount
    }

    /// Errors among the listed problems.
    public var errorCount: Int {
        problems.count { $0.severity == .error }
    }

    /// Warnings among the listed problems.
    public var warningCount: Int {
        problems.count { $0.severity == .warning }
    }
}
