import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The wheel without mouse reporting (brief T11 B test 2, TE-IN-08): the normal screen scrolls the viewport, the
/// alternate screen sends arrows under mode 1007 (honouring DECCKM) or nothing, and trackpad deltas accumulate.
@MainActor
struct GridWheelScrollTests {
    @Test func normalScreenScrollsTheViewportIntoTheScrollback() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        let rows = harness.gridRows
        // 60 lines + the empty cursor row: the screen shows lines 61 − rows … 59, then the cursor row.
        let firstScreenLine = 61 - rows
        #expect(harness.drawnTexts.first == "line\(firstScreenLine)")
        #expect(harness.view.drawnCursor != nil)
        harness.scroll(lines: 3)
        #expect(harness.view.viewport.scrollOffset == 3)
        #expect(harness.drawnTexts.first == "line\(firstScreenLine - 3)")
        #expect(harness.view.drawnRows.count == rows)
        // The cursor sits on the last screen row: three rows below the view now.
        #expect(harness.view.drawnCursor == nil)
        #expect(harness.bytes.isEmpty)
        harness.scroll(lines: -3)
        #expect(harness.view.viewport.isAtBottom)
        #expect(harness.view.drawnCursor != nil)
    }

    @Test func cursorMovesDownWithTheScreenWhileVisible() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.feed("\u{1B}[2;3H")
        harness.scroll(lines: 2)
        let cursor = try #require(harness.view.drawnCursor)
        #expect(cursor.position == TerminalCursorPosition(row: 3, column: 2))
    }

    @Test func viewportStopsAtTheOldestLine() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(30)
        harness.scroll(lines: 1000)
        let scrollback = harness.view.viewport.lines.scrollbackCount
        #expect(scrollback > 0)
        #expect(harness.view.viewport.scrollOffset == scrollback)
        #expect(harness.drawnTexts.first == "line0")
    }

    @Test func alternateScreenWithAlternateScrollSendsArrows() throws {
        let harness = try GridMouseHarness()
        harness.feed("\u{1B}[?1049h")
        harness.scroll(lines: 2)
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[A\u{1B}[A")
        harness.clearBytes()
        harness.feed("\u{1B}[?1h")
        harness.scroll(lines: -3)
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}OB\u{1B}OB\u{1B}OB")
        #expect(harness.view.viewport.isAtBottom)
    }

    @Test func alternateScreenWithoutAlternateScrollDoesNothing() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.feed("\u{1B}[?1049h\u{1B}[?1007l")
        harness.scroll(lines: 4)
        #expect(harness.bytes.isEmpty)
        #expect(harness.view.viewport.isAtBottom)
    }

    @Test func preciseDeltasAccumulate() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 0.5)
        #expect(harness.view.viewport.scrollOffset == 0)
        harness.scroll(lines: 0.5)
        #expect(harness.view.viewport.scrollOffset == 1)
    }

    @Test func newGestureDropsTheFraction() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.scroll(lines: 0.5)
        let height = harness.view.renderer.metrics.cellHeight
        let input = TerminalWheelInput(deltaY: height * 0.5, isPrecise: true, beginsGesture: true)
        harness.view.scrollWheel(input, at: harness.point(column: 0.5, row: 0.5))
        #expect(harness.view.viewport.scrollOffset == 0)
    }

    @Test func oneWheelStepScrollsLinesPerNotch() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        harness.view.scrollWheel(
            TerminalWheelInput(deltaY: 1, isPrecise: false), at: harness.point(column: 0.5, row: 0.5)
        )
        #expect(harness.view.viewport.scrollOffset == Int(TerminalMouseConstants.linesPerWheelNotch))
    }

    @Test func lineWheelEventReachesTheView() throws {
        let harness = try GridMouseHarness()
        harness.feedLines(60)
        let cgEvent = try #require(CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 1, wheel2: 0, wheel3: 0
        ))
        let event = try #require(NSEvent(cgEvent: cgEvent))
        #expect(!event.hasPreciseScrollingDeltas)
        harness.view.scrollWheel(with: event)
        #expect(harness.view.viewport.scrollOffset > 0)
    }
}
