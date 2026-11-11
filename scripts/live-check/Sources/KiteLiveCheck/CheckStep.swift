import Foundation
import LiveCheckCore

/// What one check produced: its result line, the reason to stop the run, if any, and the network watch's sample after
/// it (`nil` when the copy was not running).
struct CheckStep: Sendable {
    let line: ResultLine
    let abortReason: String?
    var network: NetworkReading?
}
