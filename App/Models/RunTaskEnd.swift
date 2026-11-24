import Foundation

/// How a tracked run of a project task ended (`RunTaskTracker`, step 47).
enum RunTaskEnd: Sendable, Equatable {
    /// The run's command finished with this exit status.
    case finished(exitStatus: Int32)
    /// The tab closed, the shell ended, or the command was still running when the shell ended.
    case endedWithoutResult
}
