import CoreKit

/// Collects problems in output order: duplicates (same path, line, column, severity and message) collapse to the
/// first one, and distinct problems past `cap` are only counted.
struct BuildProblemCollector {
    /// What makes two problems the same one (the code does not).
    private struct Key: Hashable {
        let path: String
        let line: Int
        let column: Int?
        let severity: BuildProblemSeverity
        let message: String
    }

    private let cap: Int
    private var seen: Set<Key> = []
    private var problems: [BuildProblem] = []
    private var omittedCount = 0

    init(cap: Int) {
        self.cap = cap
    }

    mutating func add(_ problem: BuildProblem) {
        let key = Key(
            path: problem.path, line: problem.line, column: problem.column, severity: problem.severity,
            message: problem.message
        )
        guard seen.insert(key).inserted else { return }
        if problems.count < cap {
            problems.append(problem)
        } else {
            omittedCount += 1
        }
    }

    var report: BuildProblemReport {
        BuildProblemReport(problems: problems, omittedCount: omittedCount)
    }
}
