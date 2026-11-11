import Foundation

/// All result lines of a run plus why it was aborted, if it was. The exit rule: aborted → 2; else any fail → 1;
/// else 0 (setup errors never reach a summary; they exit 3).
public struct RunSummary: Sendable, Equatable {
    public private(set) var lines: [ResultLine] = []
    public private(set) var abortReason: String?

    public init() {}

    public mutating func record(_ line: ResultLine) {
        lines.append(line)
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
        if isAborted {
            return .aborted
        }
        if lines.contains(where: \.outcome.isFailure) {
            return .checkFailed
        }
        return .success
    }

    /// Counts per status, in a fixed order, e.g. `PASS 3, FAIL 1, PERSON 0, NOT RUN 24`.
    public var counts: String {
        let statuses = ["PASS", "FAIL", "PERSON", "NOT RUN"]
        return statuses.map { status in
            "\(status) \(lines.filter { $0.outcome.status == status }.count)"
        }.joined(separator: ", ")
    }

    public var footer: String {
        let abort = abortReason.map { "; ABORTED: \($0)" } ?? ""
        return "\(counts)\(abort); exit \(exitStatus.rawValue)"
    }
}
