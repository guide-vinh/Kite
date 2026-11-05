import TerminalCore
import Testing

@Suite("TermRecording replayer")
struct TermRecordingReplayerTests {
    /// `ESC [ 3` | resize | `1 m x` — a sequence split by a resize, and a UTF-8 character split across reads.
    private static let recording = TermRecording(
        program: "test",
        version: "1",
        size: TermRecordingSize(rows: 24, columns: 80),
        recordedDate: "2026-11-05",
        events: [
            .output(milliseconds: 0, bytes: Array("a\u{1B}[3".utf8)),
            .resize(milliseconds: 1, size: TermRecordingSize(rows: 30, columns: 100)),
            .output(milliseconds: 2, bytes: Array("1mx".utf8) + [0xE1, 0xBA]),
            .output(milliseconds: 3, bytes: [0xBF, 0x0D]),
        ]
    )

    private static func deliveries(_ chunking: ReplayChunking) -> [ReplayDelivery] {
        var deliveries: [ReplayDelivery] = []
        TermRecordingReplayer(recording: recording).replay(chunking: chunking) {
            deliveries.append(.action($0))
        } onResize: {
            deliveries.append(.resize($0))
        }
        return deliveries
    }

    @Test(arguments: [ReplayChunking.asRecorded, .whole, .byteAtATime, .fixedSizes([2, 1])])
    func resizeArrivesBetweenTheSameBytes(chunking: ReplayChunking) {
        let deliveries = Self.deliveries(chunking)
        let resizeIndex = deliveries.firstIndex(of: .resize(TermRecordingSize(rows: 30, columns: 100)))
        #expect(resizeIndex == 1, "only `a` is complete before the resize")
        let sgr = TerminalAction.csi(CSISequence(parameters: [CSIParameter(value: 31)], final: UInt8(ascii: "m")))
        #expect(deliveries.contains(.action(sgr)))
    }

    @Test func coalescedActionsMatchAcrossChunkings() {
        let replayer = TermRecordingReplayer(recording: Self.recording)
        let recorded = replayer.actions(chunking: .asRecorded)
        #expect(recorded.parser.isInGround)
        #expect(recorded.actions.last == .execute(0x0D))
        #expect(recorded.actions.contains(.printRun(["x", "ế"])))
        for chunking in [ReplayChunking.whole, .byteAtATime, .fixedSizes([3])] {
            #expect(replayer.actions(chunking: chunking).actions == recorded.actions, "\(chunking)")
        }
    }

    @Test func fixedSizesAreCycledAndCoverEveryByte() {
        let chunks = ReplayChunking.fixedSizes([1, 3]).chunks(of: Array(0 ..< 10))
        #expect(chunks.map(\.count) == [1, 3, 1, 3, 1, 1])
        #expect(chunks.flatMap(\.self) == Array(0 ..< 10))
        #expect(ReplayChunking.fixedSizes([0]).chunks(of: [1, 2]).map(\.count) == [1, 1])
    }
}
