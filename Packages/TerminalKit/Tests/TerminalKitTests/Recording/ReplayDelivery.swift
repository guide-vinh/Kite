import TerminalCore

/// What a replayer delivered, in order: a parsed action or a resize.
enum ReplayDelivery: Equatable {
    case action(TerminalAction)
    case resize(TermRecordingSize)
}
