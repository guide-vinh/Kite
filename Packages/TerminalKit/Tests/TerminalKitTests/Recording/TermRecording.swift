/// One recorded terminal session in Kite's own `.termrec` format (version 1): header values plus timed output and
/// resize events. Input is not stored; the session script is the input.
struct TermRecording: Equatable, Sendable {
    /// First word of the first line of every `.termrec` file.
    static let magic = "KITE-TERMREC"
    /// The only format version this code reads and writes.
    static let formatVersion = 1

    /// The program that was recorded, e.g. `vim`.
    var program: String
    /// The first line of the program's `--version` output (scrubbed like the output).
    var version: String
    /// The terminal size at spawn.
    var size: TermRecordingSize
    /// The recording date as `YYYY-MM-DD` (no time, no time zone, no host).
    var recordedDate: String
    var events: [TermRecordingEvent]

    /// Every output byte in order, without timing.
    var outputBytes: [UInt8] {
        events.flatMap { event -> [UInt8] in
            if case let .output(_, bytes) = event {
                return bytes
            }
            return []
        }
    }

    /// The resize events, in order.
    var resizes: [TermRecordingSize] {
        events.compactMap { event in
            if case let .resize(_, size) = event {
                return size
            }
            return nil
        }
    }
}
