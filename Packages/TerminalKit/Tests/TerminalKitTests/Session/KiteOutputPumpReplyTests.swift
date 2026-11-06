import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// Brief T18 fix round 1, item 4 (SEC-04, F5): replies made before the PTY writer is attached wait in a buffer of
/// `TerminalLimits.maxPendingReplyBytes`; the replies of a chunk that do not fit are dropped whole and counted.
@MainActor
struct KiteOutputPumpReplyTests {
    private static let primaryAttributesQuery = Array("\u{1B}[c".utf8)
    private static let chunkBytes = 64 * 1024

    private static func pump() -> KiteOutputPump {
        KiteOutputPump(engine: TerminalEngine(columns: 80, rows: 24), logger: TerminalTestSupport.logger)
    }

    private static func deliver(_ bytes: [UInt8], to pump: KiteOutputPump) {
        bytes.withUnsafeBytes { pump.deliver($0) }
    }

    /// A chunk full of DA queries: its replies alone fill most of the cap.
    private static var floodChunk: [UInt8] {
        Array([[UInt8]](repeating: primaryAttributesQuery, count: chunkBytes / primaryAttributesQuery.count).joined())
    }

    @Test func backlogBeforeAttachStaysWithinTheCap() {
        let pump = Self.pump()
        for _ in 0 ..< 4 {
            Self.deliver(Self.floodChunk, to: pump)
        }
        let waiting = pump.waitingReplies
        #expect(waiting.bytes.count <= TerminalLimits.maxPendingReplyBytes)
        #expect(!waiting.bytes.isEmpty)
        #expect(waiting.droppedCount >= 1)
    }

    /// Replies that fit keep their order across chunks, each whole.
    @Test func smallRepliesWaitInOrder() {
        let pump = Self.pump()
        let reference = TerminalEngine(columns: 80, rows: 24)
        let chunks = [Self.primaryAttributesQuery, Array("\u{1B}[6n".utf8), Self.primaryAttributesQuery]
        var expected: [UInt8] = []
        for chunk in chunks {
            Self.deliver(chunk, to: pump)
            reference.feed(chunk)
            expected += reference.takeReplies()
        }
        #expect(pump.waitingReplies.bytes == expected)
        #expect(pump.waitingReplies.droppedCount == 0)
    }
}
