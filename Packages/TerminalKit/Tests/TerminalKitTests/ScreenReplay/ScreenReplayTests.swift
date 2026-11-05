import Foundation
import TerminalCore
import Testing

/// Replays every committed `.termrec` through parser and screen (brief T7 round B item 4, spec "Test strategy" C):
/// golden snapshots before each resize and at the end, golden replies, the same results for other chunkings, zero
/// unhandled sequences and a pinned ignored count.
@Suite("Screen replay")
struct ScreenReplayTests {
    private static let names = SessionFixtures.recordingNames()

    /// `ignoredSequenceCount` per recording, from the sequences each program sends (see the T5 inventories).
    private static let expectedIgnoredCounts: [String: Int] = [
        // `CSI > 4 ; 2 m` and twice `CSI > 4 ; m` (XTMODKEYS), `CSI ? 4 m` (XTQMODKEYS), `DCS z z ST` (probe, every
        // other DCS is ignored) and `CSI 0 % m` (vim's swallow probe). The title stack (`CSI 22/23 ; 1/2 t`), mode
        // 12 and the OSC 10/11 queries are handled.
        "vim": 6,
        // Keypad mode, the alternate screen, SGR, EL/ED/CUP and the resize: all handled.
        "less": 0,
        "git-log-p": 0,
        "git-diff": 0,
    ]

    @Test func fixtureDirectoryHasRecordings() {
        #expect(!Self.names.isEmpty, "no .termrec in Fixtures/sessions")
    }

    @Test(arguments: names)
    func snapshotsAndRepliesMatchTheGoldens(name: String) throws {
        let result = try ScreenReplayRunner.run(SessionFixtures.loadRecording(named: name), chunking: .asRecorded)
        let recording = try SessionFixtures.loadRecording(named: name)
        #expect(result.snapshots.count == recording.resizes.count + 1)
        for (index, snapshot) in result.snapshots.enumerated() {
            ScreenReplayGolden.check(snapshot, name: "\(name).\(index + 1)")
        }
        ScreenReplayGolden.check(ReplyText.text(of: result.replies), name: "\(name).replies")
    }

    @Test(arguments: names)
    func otherChunkingsGiveTheSameScreensAndReplies(name: String) throws {
        let recording = try SessionFixtures.loadRecording(named: name)
        let recorded = ScreenReplayRunner.run(recording, chunking: .asRecorded)
        for chunking in [ReplayChunking.byteAtATime, ScreenReplayRunner.oddSizes, .whole] {
            let other = ScreenReplayRunner.run(recording, chunking: chunking)
            #expect(other.snapshots == recorded.snapshots, "\(name): \(chunking)")
            #expect(other.replies == recorded.replies, "\(name): \(chunking)")
            #expect(other.ignoredSequenceCount == recorded.ignoredSequenceCount, "\(name): \(chunking)")
        }
    }

    @Test(arguments: names)
    func noSequenceIsUnhandledAndIgnoredCountIsPinned(name: String) throws {
        let result = try ScreenReplayRunner.run(SessionFixtures.loadRecording(named: name), chunking: .asRecorded)
        #expect(result.unhandledSequenceCount == 0)
        let expected = try #require(Self.expectedIgnoredCounts[name], "\(name): no ignored count pinned")
        #expect(result.ignoredSequenceCount == expected)
    }

    @Test func vimGetsExactlyItsAnswers() throws {
        let result = try ScreenReplayRunner.run(SessionFixtures.loadRecording(named: "vim"), chunking: .asRecorded)
        let lines = ReplyText.lines(of: result.replies).map { String(decoding: $0, as: UTF8.self) }
        // In the order vim asked: two cursor position reports around its probes, DA2, then OSC 11 and OSC 10 (BEL
        // ended, like the queries). XTQMODKEYS (`CSI ? 4 m`) gets nothing.
        try #require(lines.count == 5, "\(lines)")
        let cursorReport = /\e\[\d+;\d+R/
        #expect(lines[0].wholeMatch(of: cursorReport) != nil)
        #expect(lines[1].wholeMatch(of: cursorReport) != nil)
        #expect(lines[2] == "\u{1B}[>1;277;0c")
        #expect(lines[3] == "\u{1B}]11;rgb:fafa/f8f8/f5f5\u{07}")
        #expect(lines[4] == "\u{1B}]10;rgb:1d1d/1f1f/2121\u{07}")
    }

    @Test(arguments: ["less", "git-log-p", "git-diff"])
    func pagersGetNoReplies(name: String) throws {
        let result = try ScreenReplayRunner.run(SessionFixtures.loadRecording(named: name), chunking: .asRecorded)
        #expect(result.replies.isEmpty)
    }
}
