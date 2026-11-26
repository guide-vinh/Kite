import Foundation

/// All result lines of a run plus why it was aborted, if it was. The exit rule: a network violation (`NetworkAssert`)
/// → 4; else aborted, or any check NOT RUN because
/// the copy was not frontmost or the screen was locked → 2; else any fail → 1; else 0 (setup errors never reach a
/// summary; they exit 3).
public struct RunSummary: Sendable, Equatable {
    public private(set) var lines: [ResultLine] = []
    public private(set) var abortReason: String?
    /// Times the run took the user's focus (the launch plus re-activations), set at the end of the checks.
    public var focusTakes = 0
    /// The ids of the checks after which the copy was relaunched fresh (`FreshStartPolicy`), in order.
    public private(set) var freshRelaunches: [String] = []
    /// The run-wide network watch's samples that held a socket or could not be read (`results.md` "Network").
    public private(set) var networkFindings: [NetworkFinding] = []
    /// The first internet socket of the copy's process tree (`NetworkAssert`): the run stopped there.
    public private(set) var networkViolation: String?

    /// NOT RUN reasons that make the run exit 2: the check could not run because the copy was not frontmost or the
    /// screen was locked, so the run did not do its job.
    public static let abortingNotRunReasons = [FocusRegainPolicy.notFrontmostReason, SessionLockState.lockedReason]

    public init() {}

    /// Keeps a sample only when it holds a socket or was unreadable ("network: none" stays on the result line only).
    public mutating func recordNetwork(_ reading: NetworkReading, after id: String) {
        if reading.hasSockets || reading.isUnreadable {
            networkFindings.append(NetworkFinding(checkID: id, reading: reading))
        }
    }

    /// Stops the run for a socket of the copy (exit `networkUsed`).
    public mutating func stopForNetwork(_ reason: String) {
        if networkViolation == nil {
            networkViolation = reason
        }
        abort(reason)
    }

    public mutating func record(_ line: ResultLine) {
        lines.append(line)
    }

    public mutating func recordFreshRelaunch(after id: String) {
        freshRelaunches.append(id)
    }

    public mutating func abort(_ reason: String) {
        if abortReason == nil {
            abortReason = reason
        }
    }

    public var isAborted: Bool {
        abortReason != nil
    }

    public var exitStatus: RunExitStatus {
        if networkViolation != nil {
            return .networkUsed
        }
        if isAborted || lines.contains(where: Self.isAbortingNotRun) || lines.contains(where: Self.isQueued) {
            return .aborted
        }
        if lines.contains(where: \.outcome.isFailure) {
            return .checkFailed
        }
        return .success
    }

    /// A QUEUED line (focus-safe mode): the run did not finish its job, so it exits 2 like a focus NOT RUN.
    public static func isQueued(_ line: ResultLine) -> Bool {
        if case .queued = line.outcome {
            return true
        }
        return false
    }

    /// A NOT RUN line whose reason starts with one of `abortingNotRunReasons`.
    public static func isAbortingNotRun(_ line: ResultLine) -> Bool {
        guard case let .notRun(reason) = line.outcome else { return false }
        return abortingNotRunReasons.contains { reason.hasPrefix($0) }
    }

    /// Counts per status, in a fixed order, e.g. `PASS 3, FAIL 1, PERSON 0, NOT RUN 24`.
    public var counts: String {
        let queued = lines.contains { $0.outcome.status == "QUEUED" }
        let statuses = ["PASS", "FAIL", "PERSON", "NOT RUN"] + (queued ? ["QUEUED"] : [])
        return statuses.map { status in
            "\(status) \(lines.filter { $0.outcome.status == status }.count)"
        }.joined(separator: ", ")
    }

    public var footer: String {
        footer(exitStatus: exitStatus)
    }

    /// The footer with the process's final exit status (which a failed cleanup or a setup error may change).
    public func footer(exitStatus status: RunExitStatus) -> String {
        let abort = abortReason.map { "; ABORTED: \($0)" } ?? ""
        return "\(counts)\(abort); focus takes \(focusTakes); exit \(status.rawValue)"
    }
}
