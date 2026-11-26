import Foundation
import LiveCheckCore

/// What one check produced: its result line, the reason to stop the run, if any, and the network watch's sample after
/// it (`nil` when the copy was not running). `interruption`: the check stopped for a lock or a focus loss and should
/// run again from its start (`CheckResumer`); `networkViolation`: a socket of the copy, which stops the run (exit 4).
struct CheckStep: Sendable {
    let line: ResultLine
    let abortReason: String?
    var network: NetworkReading?
    var interruption: CheckInterruption?
    var networkViolation: String?
    /// Focus-safe mode: the check started and was refused input part way (QUEUED); the copy is in an unknown state,
    /// so it is relaunched fresh before the next check.
    var queuedAfterStart = false
}
