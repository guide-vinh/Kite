import Foundation

/// Why a V1 check could not go on: what it looked for and did not see in the copy. The runner fails the check with
/// this text (a missing element is a finding, never a pass).
enum V1CheckError: Error, LocalizedError {
    case notFound(String)
    case timedOut(String)
    case tool(String)

    var errorDescription: String? {
        switch self {
        case let .notFound(what): "not found in the copy: \(what)"
        case let .timedOut(what): "did not happen in time: \(what)"
        case let .tool(what): what
        }
    }
}
