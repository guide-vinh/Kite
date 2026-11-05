import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The scrollback viewport on the real view (brief T11 B test 3): scrolled up it keeps its top line while output
/// arrives, at the bottom it follows, the scrollback cap clamps it, and typing returns to the bottom when
/// `scrollsToBottomOnInput` is on.
@MainActor
struct GridViewportAnchoringTests {
    @Test func scrolledUpKeepsTheSameTopLineWhileOutputArrives() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 5)
        let top = harness.drawnTexts.first
        harness.feedLines(7, prefix: "more")
        #expect(harness.drawnTexts.first == top)
        #expect(harness.view.viewport.scrollOffset == 12)
    }

    @Test func atTheBottomOutputFollows() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.feedLines(3, prefix: "more")
        #expect(harness.view.viewport.isAtBottom)
        #expect(harness.view.drawnRows == harness.view.rows)
        #expect(harness.drawnTexts.dropLast().last == "more2")
    }

    @Test func capDropClampsTheViewport() throws {
        // The smallest cap the screen allows (`TerminalDefaults.minScrollbackLines`).
        let cap = TerminalDefaults.minScrollbackLines
        let harness = try GridMouseHarness(scrollbackLines: cap)
        harness.feedLines(cap + 60)
        harness.scroll(lines: Double(cap * 2))
        #expect(harness.view.viewport.scrollOffset == cap)
        let oldest = harness.drawnTexts.first
        harness.feedLines(5, prefix: "more")
        #expect(harness.view.viewport.scrollOffset == cap)
        #expect(harness.drawnTexts.first != oldest)
        #expect(harness.view.viewport.topLine == harness.view.viewport.lines.firstLineNumber)
    }

    @Test func inputReturnsToTheBottomWhenEnabled() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 5)
        harness.view.insertText("a", replacementRange: GridInputHarness.noReplacement)
        #expect(harness.bytes == [0x61])
        #expect(harness.view.viewport.isAtBottom)
        #expect(harness.view.viewportRows.isEmpty)
    }

    @Test func inputLeavesTheViewportWhenDisabled() throws {
        let harness = try GridMouseHarness()
        harness.view.scrollsToBottomOnInput = false
        harness.feedLines(60)
        harness.scroll(lines: 5)
        harness.view.insertText("a", replacementRange: GridInputHarness.noReplacement)
        #expect(harness.bytes == [0x61])
        #expect(harness.view.viewport.scrollOffset == 5)
    }

    @Test func pasteReturnsToTheBottom() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 5)
        harness.view.paste(text: "ls")
        #expect(harness.bytes == Array("ls".utf8))
        #expect(harness.view.viewport.isAtBottom)
    }
}
