/// One timed event of a recording. `milliseconds` counts from the spawn and never decreases along a recording.
enum TermRecordingEvent: Equatable, Sendable {
    /// The bytes of one read from the PTY master.
    case output(milliseconds: Int, bytes: [UInt8])
    /// A window size the script applied at that moment.
    case resize(milliseconds: Int, size: TermRecordingSize)
    /// Bytes the user's keys or pastes sent to the PTY (format version 2 only). Emulator replies are not input.
    case input(milliseconds: Int, bytes: [UInt8])

    var milliseconds: Int {
        switch self {
        case let .output(milliseconds, _), let .resize(milliseconds, _), let .input(milliseconds, _):
            milliseconds
        }
    }
}
