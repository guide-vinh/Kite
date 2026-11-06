import SwiftTerm
import TerminalCore

/// Replays a recording's output and resizes into TerminalCore (with `ScreenReplayRunner.configuration`) and into a
/// headless SwiftTerm `Terminal` (public API only, like the T17 throughput tests), and compares them before every
/// resize and at the end (brief T16 B2): screen, text, attributes, cursor, comparable modes, and the replies in order.
/// Input events are not fed: they went to the program, and each emulator computes its own replies.
///
/// Also checks TerminalCore against itself: the output fed as recorded and re-chunked with the fixed odd-size schedule
/// (`ScreenReplayRunner.oddSizes`) must give the same snapshots and replies.
enum ClaudeReplayComparison {
    static func run(_ recording: TermRecording) -> ReplayComparisonReport {
        var emulator = TerminalEmulator(
            columns: Int(recording.size.columns),
            rows: Int(recording.size.rows),
            configuration: ScreenReplayRunner.configuration
        )
        let delegate = ReplaySwiftTermDelegate()
        let options = SwiftTerm.TerminalOptions(
            cols: Int(recording.size.columns),
            rows: Int(recording.size.rows),
            scrollback: TerminalDefaults.scrollbackLines
        )
        let terminal = SwiftTerm.Terminal(delegate: delegate, options: options)
        var report = ReplayComparisonReport()
        var ourReplies: [UInt8] = []
        for event in recording.events {
            switch event {
            case let .output(_, bytes):
                emulator.feed(bytes)
                ourReplies += emulator.takeReplies()
                terminal.feed(byteArray: bytes)
            case let .resize(_, size):
                report.differences += compare(emulator, terminal, delegate, checkpoint: report.checkpointCount)
                report.checkpointCount += 1
                emulator.resize(columns: Int(size.columns), rows: Int(size.rows))
                terminal.resize(cols: Int(size.columns), rows: Int(size.rows))
            case .input:
                // Input went to the program; the emulators' replies are compared instead.
                break
            }
        }
        let last = report.checkpointCount
        report.differences += compare(emulator, terminal, delegate, checkpoint: last)
        report.differences += ReplayStateDiff.replyDifferences(
            ours: ourReplies, swiftTerm: delegate.replies, checkpoint: last
        )
        report.checkpointCount += 1
        report.isSelfConsistent = isSelfConsistent(recording)
        return report
    }

    private static func compare(
        _ emulator: TerminalEmulator,
        _ terminal: SwiftTerm.Terminal,
        _ delegate: ReplaySwiftTermDelegate,
        checkpoint: Int
    ) -> [ReplayDifference] {
        ReplayStateDiff.differences(
            ours: KiteReplayState.state(of: emulator),
            swiftTerm: SwiftTermReplayState.state(of: terminal, delegate: delegate),
            checkpoint: checkpoint
        )
    }

    private static func isSelfConsistent(_ recording: TermRecording) -> Bool {
        let asRecorded = ScreenReplayRunner.run(recording, chunking: .asRecorded)
        let rechunked = ScreenReplayRunner.run(recording, chunking: ScreenReplayRunner.oddSizes)
        return asRecorded.snapshots == rechunked.snapshots && asRecorded.replies == rechunked.replies
    }
}
