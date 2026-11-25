import Foundation

/// Why an editor-group check could not go on: what it looked for and did not find in the copy. The runner fails the
/// check with this text (a missing element is a finding, never a pass).
enum EditorCheckError: Error, LocalizedError {
    case notFound(String)
    case timedOut(String)
    case noKey([String])
    case notAFixture(String)

    var errorDescription: String? {
        switch self {
        case let .notFound(what): "not found in the copy: \(what)"
        case let .timedOut(what): "did not happen in time: \(what)"
        case let .noKey(path): "menu item has no key: \(path.joined(separator: " > "))"
        case let .notAFixture(path): "refusing to write outside the fixtures: \(path)"
        }
    }
}
