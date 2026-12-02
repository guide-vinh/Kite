/// Where a tool call stands.
public enum ChatToolCallStatus: Sendable, Equatable {
    /// No result is in the transcript yet.
    case running
    /// The tool returned a result.
    case ok
    /// The tool returned an error (`is_error`).
    case error
    /// The user interrupted the tool.
    case interrupted
}
