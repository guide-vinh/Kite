/// Why the live-recording scrubber refused a recording (brief T16 B1). No case carries recorded text.
enum LiveScrubError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The stream a problem was found in.
    enum Field: String, Sendable {
        case output
        case input
        case header
    }

    /// Scrubbing changed the parser's non-print actions of a stream (a secret sat inside a sequence).
    case structureChanged(Field)
    /// After scrubbing, a pattern is still present in a field.
    case unscrubbed(LiveScrubPattern, Field)

    var description: String {
        switch self {
        case let .structureChanged(field):
            "scrubbing would change the escape-sequence structure of the \(field.rawValue) stream"
        case let .unscrubbed(pattern, field):
            "a \(pattern.rawValue) is still present in the \(field.rawValue)"
        }
    }
}
