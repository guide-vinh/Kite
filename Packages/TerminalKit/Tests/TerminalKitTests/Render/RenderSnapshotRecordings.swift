@testable import TerminalKit
import Testing

/// The T5 recordings replayed into a `TerminalEngine` up to a checkpoint where the program's screen is full: the
/// last output event before the quit key (the next event is the program's exit sequence).
enum RenderSnapshotRecordings {
    struct Checkpoint {
        let recording: String
        /// Index of the last event fed (inclusive).
        let lastEvent: Int
        /// Bytes the event after the checkpoint starts with or contains (the quit), proving where the checkpoint is.
        let quitMarker: [UInt8]
    }

    /// vim: event 12 ends the redraw after the resize to 30x100; event 13 echoes `:qa!`.
    /// less: event 9 is the full redraw at 30x100 ending in `(END)`; event 10 leaves the alternate screen after `q`.
    /// git diff: event 3 ends the second page with the `:` prompt; event 4 is the pager's exit after `q`.
    static let vim = Checkpoint(recording: "vim", lastEvent: 12, quitMarker: Array(":qa!".utf8))
    static let less = Checkpoint(recording: "less", lastEvent: 9, quitMarker: Array("\u{1B}[?1049l".utf8))
    static let gitDiff = Checkpoint(recording: "git-diff", lastEvent: 3, quitMarker: Array("\u{1B}[?1l".utf8))

    /// The full frame of the screen at `checkpoint`.
    static func frame(at checkpoint: Checkpoint) throws -> TerminalFrame {
        let recording = try SessionFixtures.loadRecording(named: checkpoint.recording)
        try #require(recording.events.count > checkpoint.lastEvent + 1)
        guard case let .output(_, quit) = recording.events[checkpoint.lastEvent + 1] else {
            throw CheckpointError.noQuitEvent
        }
        try #require(ByteSearch.contains(checkpoint.quitMarker, in: quit), "the event after the checkpoint is the quit")
        let engine = TerminalEngine(columns: Int(recording.size.columns), rows: Int(recording.size.rows))
        for event in recording.events[...checkpoint.lastEvent] {
            switch event {
            case let .output(_, bytes):
                engine.feed(bytes)
            case let .resize(_, size):
                engine.resize(columns: Int(size.columns), rows: Int(size.rows))
            case .input:
                // Input went to the program, not to the screen.
                break
            }
        }
        return engine.takeFrame()
    }

    enum CheckpointError: Error {
        case noQuitEvent
    }
}
