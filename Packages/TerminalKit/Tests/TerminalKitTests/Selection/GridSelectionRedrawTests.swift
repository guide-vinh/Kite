import AppKit
@testable import TerminalKit
import Testing

/// Brief KE-A (SEL1 parity on the Kite engine): a program that redraws like Claude Code (`ClaudeLikeOutput`) keeps a
/// selection while the selected characters stay the same, clears it when they change, and never clears it during a
/// press. Rows of the fake program: 0 "alpha beta gamma", 1 "second line of output", 2 spinner, 3 "> ask anything",
/// 4 "status: main"; rows 2–4 are rewritten on every tick.
@MainActor
struct GridSelectionRedrawTests {
    private static let askRow = 3.5
    private static let ask = "> ask anything"

    private func harness() throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.firstFrame())
        return harness
    }

    @Test func classicRedrawKeepsSelectedTranscriptText() throws {
        let harness = try harness()
        try harness.drag(from: (0.2, 0.5), through: [(2.5, 0.5), (5.0, 0.5)])
        #expect(harness.copiedText() == "alpha")
        for tick in 1 ... 5 {
            harness.feed(ClaudeLikeOutput.redraw(tick: tick))
        }
        #expect(harness.copiedText() == "alpha")
    }

    @Test func identicalRewriteOfTheSelectedRowKeepsIt() throws {
        let harness = try harness()
        try harness.drag(from: (0.2, Self.askRow), through: [(14.0, Self.askRow)])
        #expect(harness.copiedText() == Self.ask)
        for tick in 1 ... 3 {
            harness.feed(ClaudeLikeOutput.redraw(tick: tick))
        }
        #expect(harness.copiedText() == Self.ask)
    }

    @Test func changeInTheSelectedCellsClearsIt() throws {
        let harness = try harness()
        try harness.drag(from: (0.2, 2.5), through: [(9.0, 2.5)])
        #expect(harness.view.selection != nil)
        harness.feed(ClaudeLikeOutput.redraw(tick: 1))
        harness.passSelectionCheckDelay()
        #expect(harness.view.selection == nil)
    }

    /// Colours are not text: the same characters in another colour keep the selection.
    @Test func recolouredSelectedTextKeepsIt() throws {
        let harness = try harness()
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        harness.feed("\u{1B}7\u{1B}[1;1H\u{1B}[31malpha\u{1B}[0m\u{1B}8")
        #expect(harness.copiedText() == "alpha")
    }

    @Test func tripleClickedLineSurvivesRedraws() throws {
        let harness = try harness()
        try harness.click(column: 3.5, row: Self.askRow, clickCount: 3)
        #expect(harness.copiedText() == Self.ask)
        for tick in 1 ... 3 {
            harness.feed(ClaudeLikeOutput.redraw(tick: tick))
        }
        #expect(harness.copiedText() == Self.ask)
    }

    /// Redraws of the row under the drag between drag events keep the press anchor.
    @Test func dragDuringRedrawsKeepsItsAnchor() throws {
        let harness = try harness()
        try harness.press(column: 0.2, row: Self.askRow)
        try harness.dragTo(column: 2.5, row: Self.askRow)
        harness.feed(ClaudeLikeOutput.redraw(tick: 1))
        try harness.dragTo(column: 8.5, row: Self.askRow)
        harness.feed(ClaudeLikeOutput.redraw(tick: 2))
        try harness.dragTo(column: 14.0, row: Self.askRow)
        try harness.release(column: 14.0, row: Self.askRow)
        #expect(harness.copiedText() == Self.ask)
    }

    /// While the button is down the frame never clears; the release judges the change: it copies nothing, and the
    /// selection goes once the check delay has passed with the text still changed (fix round 1).
    @Test func changeDuringAPressIsJudgedAtTheRelease() throws {
        let harness = try harness()
        harness.view.inputBehavior = { TerminalInputBehavior(copiesOnSelect: true) }
        try harness.press(column: 0.2, row: 2.5)
        try harness.dragTo(column: 9.0, row: 2.5)
        harness.feed(ClaudeLikeOutput.redraw(tick: 1))
        #expect(harness.view.selection != nil)
        harness.pasteboard.clearContents()
        try harness.release(column: 9.0, row: 2.5)
        #expect(harness.pasteboard.string(forType: .string) == nil)
        harness.passSelectionCheckDelay()
        #expect(harness.view.selection == nil)
        #expect(harness.pasteboard.string(forType: .string) == nil)
    }

    /// Fullscreen renderer: alternate screen, tracking 1000/1002/1003/1006, synchronized frames rewriting every row.
    @Test func fullscreenFramesKeepAnOptionDragSelection() throws {
        let harness = try GridMouseHarness()
        harness.feed(ClaudeLikeOutput.alternateScreenOn + ClaudeLikeOutput.mouseTrackingOn)
        harness.feed(ClaudeLikeOutput.fullscreenFrame(tick: 0))
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)], modifiers: .option)
        #expect(harness.copiedText() == "alpha")
        for tick in 1 ... 4 {
            harness.feed(ClaudeLikeOutput.fullscreenFrame(tick: tick))
        }
        #expect(harness.copiedText() == "alpha")
    }

    /// Synchronized output (2026): the held frame is not judged; the published frame rewrote the row identically.
    @Test func synchronizedIdenticalRewriteKeepsIt() throws {
        let harness = try harness()
        try harness.drag(from: (0.2, 0.5), through: [(5.0, 0.5)])
        harness.feed("\u{1B}[?2026h\u{1B}7\u{1B}[1;1H\u{1B}[2K")
        // Held: no frame is published, so nothing judged the erased row (copy would read the live buffer).
        #expect(harness.view.selection != nil)
        harness.feed("alpha beta gamma\u{1B}8\u{1B}[?2026l")
        #expect(harness.copiedText() == "alpha")
    }
}
