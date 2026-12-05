import Foundation

/// Where the latest run of a project task is (step 47, FR-RUN-06): shown in the Problems header.
enum RunState: Sendable, Equatable, Codable {
    /// The command was typed and has not ended yet (or, without shell integration, its end is not known).
    case running
    /// The command ended with exit status 0.
    case succeeded
    /// The command ended with a non-zero exit status.
    case failed(exitStatus: Int32)
    /// The run tab was closed, or its shell ended, before the command reported its end.
    case endedWithoutResult
    /// Without shell integration: the problems come from the tab's output, read on request (Read Output).
    case readFromOutput

    /// The state of a command that ended with `exitStatus`.
    init(exitStatus: Int32) {
        self = exitStatus == 0 ? .succeeded : .failed(exitStatus: exitStatus)
    }

    /// Whether the run can still end (the tracker's end is still taken).
    var isRunning: Bool {
        self == .running
    }
}
