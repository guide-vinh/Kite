import CoreKit
import Foundation

/// One row of the Run segment's Problems list (step 47, FR-RUN-08): the parsed problem and where its path leads.
struct RunProblemRow: Sendable, Equatable, Identifiable {
    /// The problem's place in the report (stable for one run's list).
    let id: Int
    let problem: BuildProblem
    let location: ProblemLocation

    /// The file name shown on the row: the last component of the path as printed.
    var fileName: String {
        let name = (problem.path as NSString).lastPathComponent
        return name.isEmpty ? problem.path : name
    }

    /// "12:5", or "12" when the tool printed no column.
    var position: String {
        guard let column = problem.column else {
            return String(problem.line)
        }
        return "\(problem.line):\(column)"
    }

    /// The 1-based column the editor opens at (column 1 when none was printed).
    var openColumn: Int {
        problem.column ?? 1
    }

    /// Only a resolved row opens; an unresolved one is dimmed (never a dead click).
    var isOpenable: Bool {
        location.url != nil
    }

    /// The path shown in the help: relative to the project for a resolved row, else as printed.
    var helpPath: String {
        guard case let .file(_, relativePath) = location else {
            return problem.path
        }
        return relativePath
    }
}
