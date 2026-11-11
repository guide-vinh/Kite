import Foundation

/// A check ran past its catalog `timeout`.
struct CheckTimedOut: Error, LocalizedError {
    let timeout: Duration

    var errorDescription: String? {
        "timed out after \(timeout)"
    }
}
