import CoreKit
import Foundation

/// The problems of one run, resolved against the disk (step 47, FR-RUN-08).
struct RunProblemList: Sendable, Equatable {
    let rows: [RunProblemRow]
    /// Distinct problems past the parser's cap, not listed ("N more not shown").
    let omittedCount: Int
    let errorCount: Int
    let warningCount: Int

    init(report: BuildProblemReport, locations: [ProblemLocation]) {
        rows = zip(report.problems, locations).enumerated().map { index, pair in
            RunProblemRow(id: index, problem: pair.0, location: pair.1)
        }
        omittedCount = report.omittedCount
        errorCount = report.errorCount
        warningCount = report.warningCount
    }
}
