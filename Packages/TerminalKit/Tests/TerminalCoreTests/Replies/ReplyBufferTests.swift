@testable import TerminalCore
import Testing

/// The pending reply buffer is capped (`TerminalLimits.maxPendingReplyBytes`, TE-SEC-06): replies past the cap are
/// dropped whole and counted, never cut, never trapping.
struct ReplyBufferTests {
    private typealias Probe = ReplyProbe

    @Test func capIsSixtyFourKiB() {
        #expect(TerminalLimits.maxPendingReplyBytes == 64 * 1024)
        #expect(TerminalLimits.maxIdentityFieldLength == 64)
    }

    @Test func queriesPastTheCapAreDroppedWholeAndCounted() {
        let reply = Probe.bytes("^[[0n")
        let fitting = TerminalLimits.maxPendingReplyBytes / reply.count
        let queries = fitting + 100
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Array((0 ..< queries).map { _ in Probe.csi("5n") }.joined()))
        let replies = emulator.takeReplies()
        #expect(replies.count <= TerminalLimits.maxPendingReplyBytes)
        #expect(replies.count == fitting * reply.count)
        #expect(emulator.screen.droppedReplyCount == queries - fitting)
        #expect(replies.suffix(reply.count).elementsEqual(reply))
    }

    @Test func takingFreesRoomAgain() {
        var buffer = TerminalReplyBuffer(capacity: 10)
        buffer.append(Array(repeating: 1, count: 6))
        buffer.append(Array(repeating: 2, count: 6))
        #expect(buffer.bytes == Array(repeating: 1, count: 6))
        #expect(buffer.droppedCount == 1)
        #expect(buffer.take().count == 6)
        buffer.append(Array(repeating: 3, count: 10))
        #expect(buffer.bytes.count == 10)
        buffer.append([4])
        #expect(buffer.droppedCount == 2)
    }

    @Test func smallCapEmulatorDropsTheReplyThatDoesNotFit() {
        var emulator = TerminalEmulator(
            columns: 10,
            rows: 3,
            scrollbackLineCap: 10,
            maxScrollbackBytes: 1000,
            maxStyles: 8,
            maxPendingReplyBytes: 12
        )
        emulator.feed(Probe.csi("5n") + Probe.csi("c") + Probe.csi("5n"))
        // `^[[0n` (4) fits, `^[[?62;22c` (10) does not, the second `^[[0n` does.
        #expect(emulator.takeReplies() == Probe.bytes("^[[0n^[[0n"))
        #expect(emulator.screen.droppedReplyCount == 1)
    }

    @Test func risKeepsQueuedRepliesAndTheDroppedCount() {
        var emulator = TerminalEmulator(
            columns: 10,
            rows: 3,
            scrollbackLineCap: 10,
            maxScrollbackBytes: 1000,
            maxStyles: 8,
            maxPendingReplyBytes: 12
        )
        emulator.feed(Probe.csi("5n") + Probe.csi("c") + ScreenInput.esc("c") + Probe.csi("6n"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[0n^[[1;1R"))
        #expect(emulator.screen.droppedReplyCount == 1)
    }
}
