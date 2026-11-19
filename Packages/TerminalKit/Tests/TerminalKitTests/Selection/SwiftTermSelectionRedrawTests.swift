import AppKit
@testable import TerminalKit
import Testing

/// Brief SEL1, symptoms 1 and 2 on the SwiftTerm engine (the default): a program that redraws like Claude Code (a
/// spinner tick every ~100 ms, the live region rewritten with line feeds) must not take the selection away, and a drag
/// under way must keep its anchor. SwiftTerm v1.19.0 cleared the selection on every line feed
/// (`MacTerminalView.linefeed(source:)` while mouse reporting is allowed), so each tick dropped it.
@MainActor
struct SwiftTermSelectionRedrawTests {
    @Test func classicRedrawKeepsSelectedTranscriptText() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 0.5), through: [(2.5, 0.5), (5.0, 0.5)])
        let selected = try #require(harness.selection)
        #expect(selected.hasPrefix("alpha"))
        for tick in 1 ... 5 {
            harness.output(ClaudeLikeOutput.redraw(tick: tick))
        }
        harness.settle()
        #expect(harness.selection == selected)
    }

    @Test func identicalRewriteOfTheSelectedRowKeepsIt() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 3.5), through: [(5.0, 3.5)])
        let selected = try #require(harness.selection)
        for tick in 1 ... 3 {
            harness.output(ClaudeLikeOutput.redraw(tick: tick))
            harness.settle()
        }
        #expect(harness.selection == selected)
    }

    @Test func changeInTheSelectedCellsClearsIt() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 2.5), through: [(9.0, 2.5)])
        #expect(harness.selection != nil)
        harness.output(ClaudeLikeOutput.redraw(tick: 1))
        harness.settle()
        #expect(harness.selection == nil)
    }

    /// The view queues the check itself after output (the other tests run it at once with `settle()`).
    @Test func queuedCheckRunsAfterOutput() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.drag(from: (0.5, 2.5), through: [(9.0, 2.5)])
        #expect(harness.selection != nil)
        harness.output(ClaudeLikeOutput.redraw(tick: 1))
        #expect(harness.view.selectionKeeping.isCheckQueued)
        try await harness.waitForQueuedCheck()
        #expect(harness.selection == nil)
    }

    /// Symptom 1: output between two drag events used to drop the selection, and the next drag event started a new
    /// one at the pointer, so the drag selected (almost) nothing.
    @Test func dragDuringRedrawsKeepsItsAnchor() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.press(column: 0.5, row: 0.5)
        try harness.dragTo(column: 2.5, row: 0.5)
        harness.output(ClaudeLikeOutput.redraw(tick: 1))
        try harness.dragTo(column: 8.5, row: 0.5)
        harness.output(ClaudeLikeOutput.redraw(tick: 2))
        try harness.dragTo(column: 10.0, row: 0.5)
        try harness.release(column: 10.0, row: 0.5)
        harness.settle()
        #expect(harness.selection == "alpha beta")
    }

    /// The anchor is the press point, not the first drag event (a fast drag's first event can be cells away).
    @Test func dragStartsAtThePressPoint() throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.press(column: 0.2, row: 0.5)
        try harness.dragTo(column: 6.5, row: 0.5)
        try harness.dragTo(column: 10.0, row: 0.5)
        try harness.release(column: 10.0, row: 0.5)
        #expect(harness.selection == "alpha beta")
    }

    @Test func tripleClickedLineSurvivesRedraws() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.firstFrame())
        try harness.click(column: 3.5, row: 1.5, clicks: 3)
        let line = try #require(harness.selection)
        #expect(line.hasPrefix("second line of output"))
        harness.output(ClaudeLikeOutput.redraw(tick: 1))
        harness.settle()
        #expect(harness.selection == line)
    }

    /// Fullscreen renderer: alternate screen, mouse tracking 1000/1002/1003/1006, synchronized frames that rewrite
    /// every row. An Option-drag selects; the next frames keep the unchanged rows' selection.
    @Test func fullscreenFramesKeepAnOptionDragSelection() async throws {
        let harness = try SwiftTermSelectionHarness()
        harness.output(ClaudeLikeOutput.alternateScreenOn + ClaudeLikeOutput.mouseTrackingOn)
        harness.output(ClaudeLikeOutput.fullscreenFrame(tick: 0))
        try harness.drag(from: (0.5, 0.5), through: [(5.0, 0.5)], modifiers: .option)
        #expect(harness.selection == "alpha")
        for tick in 1 ... 4 {
            harness.output(ClaudeLikeOutput.fullscreenFrame(tick: tick))
        }
        harness.settle()
        #expect(harness.selection == "alpha")
    }
}
