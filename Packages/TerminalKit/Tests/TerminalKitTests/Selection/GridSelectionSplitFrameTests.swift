import AppKit
@testable import TerminalKit
import Testing

/// Brief KE-A fix round 1: the check reads the text from the same state as the frame, so a frame published in the
/// middle of a synchronized (2026) redraw is not judged; and a mismatch clears only when it is still there
/// `TerminalKitTiming.selectionOutputCheckDelay` later, so an erase and its rewrite in two frames keep the selection.
/// Row 0 of the fake program is "alpha beta gamma".
@MainActor
struct GridSelectionSplitFrameTests {
    private static let erase = "\u{1B}7\u{1B}[1;1H\u{1B}[2K\u{1B}8"
    private static let rewrite = "\u{1B}7\u{1B}[1;1Halpha beta gamma\u{1B}8"
    private static let change = "\u{1B}7\u{1B}[1;1Hxx\u{1B}8"
    private static let otherRow = "\u{1B}7\u{1B}[5;1Hzz\u{1B}8"

    private func selectedAlpha() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        #expect(harness.copiedText() == "alpha")
        return harness
    }

    /// Frames published by the hold timeout while 2026 is still set show a half-drawn screen: not judged.
    @Test func framesPublishedMidSynchronizedRedrawAreNotJudged() throws {
        let harness = try selectedAlpha()
        harness.feed("\u{1B}[?2026h\u{1B}7\u{1B}[1;1H\u{1B}[2K")
        harness.advanceClock(by: TerminalKitTiming.synchronizedOutputTimeout)
        harness.view.renderNextFrame()
        #expect(harness.view.selection != nil)
        harness.feed("\u{1B}[2;1H\u{1B}[2K")
        harness.advanceClock(by: TerminalKitTiming.synchronizedOutputTimeout)
        harness.view.renderNextFrame()
        #expect(harness.view.selection != nil)
        harness.feed("\u{1B}[1;1Halpha beta gamma\u{1B}[2;1Hsecond line of output\u{1B}8\u{1B}[?2026l")
        #expect(harness.copiedText() == "alpha")
    }

    /// Without 2026 the erase and the identical rewrite land in two frames: kept, and the match cancels the clear.
    @Test func eraseAndRewriteInTwoFramesKeepIt() throws {
        let harness = try selectedAlpha()
        harness.feed(Self.erase)
        #expect(harness.view.selection != nil)
        harness.feed(Self.rewrite)
        #expect(harness.copiedText() == "alpha")
        harness.advanceClock(by: TerminalKitTiming.selectionOutputCheckDelay)
        harness.feed(Self.otherRow)
        #expect(harness.copiedText() == "alpha")
    }

    /// A real change is still cleared by the first frame at least the delay later.
    @Test func realChangeClearsAfterTheDelay() throws {
        let harness = try selectedAlpha()
        harness.feed(Self.change)
        harness.advanceClock(by: TerminalKitTiming.selectionOutputCheckDelay)
        harness.feed(Self.otherRow)
        #expect(harness.view.selection == nil)
    }

    /// A selection made while 2026 holds a frame reads a half-drawn row: re-taken from the published frame.
    @Test func snapshotTakenDuringASynchronizedHoldIsRetaken() throws {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        harness.feed("\u{1B}[?2026h\u{1B}7\u{1B}[1;1H\u{1B}[2K")
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        harness.feed("alpha beta gamma\u{1B}8\u{1B}[?2026l")
        #expect(harness.copiedText() == "alpha")
        harness.advanceClock(by: TerminalKitTiming.selectionOutputCheckDelay)
        harness.feed(Self.otherRow)
        #expect(harness.copiedText() == "alpha")
    }

    /// No frame after the change: the one-shot timer clears it when the delay has passed.
    @Test func realChangeWithoutAnotherFrameClearsByTheTimer() throws {
        let harness = try selectedAlpha()
        harness.feed(Self.change)
        #expect(harness.view.selection != nil)
        #expect(harness.view.selectionKeeping.checkTimer != nil)
        harness.passSelectionCheckDelay()
        #expect(harness.view.selection == nil)
        #expect(harness.view.selectionKeeping.checkTimer == nil)
    }

    /// The release found the row erased: copy on select waits, and runs once the rewrite keeps the selection.
    @Test func releaseDuringASplitFrameCopiesOnceKept() throws {
        let harness = try GridMouseHarness()
        harness.view.inputBehavior = { TerminalInputBehavior(copiesOnSelect: true) }
        harness.feed(ClaudeLikeOutput.firstFrame())
        try harness.press(column: 0.2, row: 0.5)
        try harness.dragTo(column: 5.0, row: 0.5)
        harness.feed(Self.erase)
        harness.pasteboard.clearContents()
        try harness.release(column: 5.0, row: 0.5)
        #expect(harness.pasteboard.string(forType: .string) == nil)
        harness.feed(Self.rewrite)
        #expect(harness.pasteboard.string(forType: .string) == "alpha")
        #expect(harness.view.selection != nil)
    }
}
