/// One recorded terminal session in Kite's own `.termrec` format: header values plus timed events.
///
/// - Version 1 (scripted sessions, the committed fixtures): output and resize events. Input is not stored; the session
///   script is the input.
/// - Version 2 (the live recorder, brief T16; never committed): version 1 plus input events, the bytes the user's keys
///   and pastes sent to the PTY. Replies of the emulator are not recorded; a replay recomputes them.
struct TermRecording: Equatable, Sendable {
    /// First word of the first line of every `.termrec` file.
    static let magic = "KITE-TERMREC"
    /// The scripted-session format: output and resizes only.
    static let version1 = 1
    /// The live-recorder format: version 1 plus input events.
    static let version2 = 2
    /// Every format version this code reads and writes.
    static let supportedVersions: ClosedRange<Int> = version1 ... version2

    /// The program that was recorded, e.g. `vim`.
    var program: String
    /// The first line of the program's `--version` output (scrubbed like the output).
    var version: String
    /// The terminal size at spawn.
    var size: TermRecordingSize
    /// The recording date as `YYYY-MM-DD` (no time, no time zone, no host).
    var recordedDate: String
    var events: [TermRecordingEvent]
    /// The format version of the file (`version1` or `version2`); the encoder writes this one.
    var formatVersion = TermRecording.version1

    /// Every output byte in order, without timing. Input events are not part of it.
    var outputBytes: [UInt8] {
        events.flatMap { event -> [UInt8] in
            if case let .output(_, bytes) = event {
                return bytes
            }
            return []
        }
    }

    /// Every input byte in order, without timing (version 2 only; empty for version 1).
    var inputBytes: [UInt8] {
        events.flatMap { event -> [UInt8] in
            if case let .input(_, bytes) = event {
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
