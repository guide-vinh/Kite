import Foundation
import LiveCheckCore

/// What one check produced: its result line, and the reason to stop the run, if any.
struct CheckStep: Sendable {
    let line: ResultLine
    let abortReason: String?
}
