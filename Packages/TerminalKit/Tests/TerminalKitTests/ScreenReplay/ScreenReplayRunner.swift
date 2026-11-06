import TerminalCore

/// Feeds a recording's output into a `TerminalEmulator` at the recorded size (brief T7 round B item 4), applying
/// each resize event with `resize(columns:rows:)`, and collects a snapshot (with scrollback) right before each
/// resize and at the end, every reply byte in order, and the sequence counters.
enum ScreenReplayRunner {
    /// The fixed configuration of every replay: a test identity and fixed theme colours, nothing from the machine.
    static let configuration = TerminalEmulatorConfiguration(
        identity: TerminalIdentity(name: "Kite", version: "0.0-test"),
        reportColors: TerminalReportColors(
            foreground: TerminalRGB(red: 0x1D, green: 0x1F, blue: 0x21),
            background: TerminalRGB(red: 0xFA, green: 0xF8, blue: 0xF5),
            cursor: TerminalRGB(red: 0x00, green: 0x7A, blue: 0xFF)
        )
    )

    /// A deterministic odd-size schedule (the one `SessionReplayTests` uses), cycled.
    static let oddSizes = ReplayChunking.fixedSizes([1, 3, 7, 13, 31, 2, 64])

    static func run(_ recording: TermRecording, chunking: ReplayChunking) -> ScreenReplayResult {
        var emulator = TerminalEmulator(
            columns: Int(recording.size.columns),
            rows: Int(recording.size.rows),
            configuration: configuration
        )
        var result = ScreenReplayResult()
        var pending: [UInt8] = []
        for event in recording.events {
            switch event {
            case let .output(_, bytes):
                if chunking == .asRecorded {
                    feed(bytes[...], to: &emulator, result: &result)
                } else {
                    pending += bytes
                }
            case let .resize(_, size):
                flush(&pending, chunking: chunking, to: &emulator, result: &result)
                result.snapshots.append(snapshot(of: emulator))
                emulator.resize(columns: Int(size.columns), rows: Int(size.rows))
            case .input:
                // Input went to the program, not to the screen; the emulator recomputes its replies.
                break
            }
        }
        flush(&pending, chunking: chunking, to: &emulator, result: &result)
        result.snapshots.append(snapshot(of: emulator))
        result.unhandledSequenceCount = emulator.unhandledSequenceCount
        result.ignoredSequenceCount = emulator.ignoredSequenceCount
        return result
    }

    private static func flush(
        _ pending: inout [UInt8],
        chunking: ReplayChunking,
        to emulator: inout TerminalEmulator,
        result: inout ScreenReplayResult
    ) {
        for chunk in chunking.chunks(of: pending) {
            feed(chunk, to: &emulator, result: &result)
        }
        pending = []
    }

    private static func feed(
        _ bytes: ArraySlice<UInt8>,
        to emulator: inout TerminalEmulator,
        result: inout ScreenReplayResult
    ) {
        emulator.feed(bytes)
        result.replies += emulator.takeReplies()
    }

    private static func snapshot(of emulator: TerminalEmulator) -> String {
        TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true)
    }
}
