import CoreKit
import Foundation

/// A project's latest run as it is remembered (`AppSettings.runResults`, STATEFIX): the task, its folder, how it ended
/// and its problems (at most `Limits.maxRememberedRunProblems`; the rest counted in `omittedCount`). Only the result
/// comes back after a relaunch: nothing is run again, and a run that was still going reads as ended without a result.
struct RunResultRecord: Codable, Sendable, Equatable {
    /// The project folder (the key of the record).
    let project: URL
    let task: ProjectTask
    let folder: URL
    let state: RunState
    /// `nil`: the run had no list yet (still running, or ended without a result).
    let problems: [BuildProblem]?
    let omittedCount: Int

    init(project: URL, run: RunRecord, limit: Int = Limits.maxRememberedRunProblems) {
        self.project = project
        task = run.task
        folder = run.folder
        state = run.state
        let all = run.problems?.rows.map(\.problem)
        problems = all.map { Array($0.prefix(limit)) }
        omittedCount = (run.problems?.omittedCount ?? 0) + max((all?.count ?? 0) - limit, 0)
    }

    /// The run to show again: a new id and no tab (Read Output and Run Again find none, so Run Again opens a new tab
    /// only when the user asks); a run that was still going ended without a result.
    var restoredRun: RunRecord {
        var run = RunRecord(task: task, tabID: UUID(), folder: folder)
        run.state = state.isRunning ? .endedWithoutResult : state
        return run
    }

    /// The remembered problems as the parser's report, `nil` without a list.
    var report: BuildProblemReport? {
        problems.map { BuildProblemReport(problems: $0, omittedCount: omittedCount) }
    }

    /// `records` with `record` stored for its project: moved to the front, other projects kept, the oldest dropped
    /// beyond `limit`.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.project.standardizedFileURL != record.project.standardizedFileURL }
        return Array(([record] + others).prefix(limit))
    }

    /// The record stored for `project`, if any.
    static func record(for project: URL, in records: [Self]) -> Self? {
        records.first { $0.project.standardizedFileURL == project.standardizedFileURL }
    }
}
