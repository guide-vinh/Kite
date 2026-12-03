/// Why a step of the session facts reader found nothing (step 52). Never shown to the user: the reader answers `nil`
/// (`AgentSessionFactsReading`), so this is not a `LocalizedError`; the cases are logged by name only, never with a
/// path or a value.
enum AgentSessionFactsError: Error, Sendable, Equatable {
    /// The file or folder does not exist.
    case missing
    /// It exists but could not be read (permission, I/O).
    case unreadable
    /// It is bigger than the reader's limit for it.
    case tooLarge
    /// Its content is not what the tool writes (not JSON, required fields absent, an unsafe session id).
    case malformed
    /// The pid file belongs to an earlier process with the same pid (D4).
    case startTimeMismatch
    /// No Codex rollout, or more than one, matches the tab (D3).
    case noSingleMatch
    /// The file, with every symbolic link resolved, lies outside its config folder: never followed there.
    case outsideConfigFolder

    /// The case name, for the log.
    var logLabel: String {
        switch self {
        case .missing: "missing"
        case .unreadable: "unreadable"
        case .tooLarge: "tooLarge"
        case .malformed: "malformed"
        case .startTimeMismatch: "startTimeMismatch"
        case .noSingleMatch: "noSingleMatch"
        case .outsideConfigFolder: "outsideConfigFolder"
        }
    }
}
