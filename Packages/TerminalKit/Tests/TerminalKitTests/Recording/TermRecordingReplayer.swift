import TerminalCore

/// Feeds a recording's output into a fresh `VTParser` and hands every action and every resize to closures.
///
/// No screen model is attached yet (T4 is not on `main`). A screen plugs in later through the two closures — actions
/// to the screen, resizes to its resize — without changing the replayer.
struct TermRecordingReplayer {
    let recording: TermRecording

    /// Replays the recording and returns the parser in its final state.
    @discardableResult
    func replay(
        chunking: ReplayChunking,
        onAction: (TerminalAction) -> Void,
        onResize: (TermRecordingSize) -> Void = { _ in }
    ) -> VTParser {
        var parser = VTParser()
        for segment in segments() {
            let feeds = chunking == .asRecorded ? segment.reads.map { $0[...] } : chunking.chunks(of: segment.joined)
            for feed in feeds {
                parser.feed(feed, into: onAction)
            }
            if let size = segment.resizeAfter {
                onResize(size)
            }
        }
        return parser
    }

    /// The coalesced actions (adjacent print runs joined) of one replay.
    func actions(chunking: ReplayChunking) -> (actions: [TerminalAction], parser: VTParser) {
        var actions: [TerminalAction] = []
        let parser = replay(chunking: chunking) { actions.append($0) }
        return (ActionCoalescer.coalesced(actions), parser)
    }

    /// The output reads between resizes; each segment ends with the resize that follows it (the last with none).
    private func segments() -> [(reads: [[UInt8]], joined: [UInt8], resizeAfter: TermRecordingSize?)] {
        var segments: [(reads: [[UInt8]], joined: [UInt8], resizeAfter: TermRecordingSize?)] = []
        var reads: [[UInt8]] = []
        for event in recording.events {
            switch event {
            case let .output(_, bytes):
                reads.append(bytes)
            case let .resize(_, size):
                segments.append((reads, reads.flatMap(\.self), size))
                reads = []
            case .input:
                // Input went to the program, not to the parser.
                break
            }
        }
        segments.append((reads, reads.flatMap(\.self), nil))
        return segments
    }
}
