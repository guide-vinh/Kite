import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `firstRect(forCharacterRange:actualRange:)` (TE-IN-01): the candidate window opens at the cursor cell in screen
/// coordinates, moved right past the marked text before the range start.
@MainActor
struct GridFirstRectTests {
    /// The screen rect of the cell at zero-based (`row`, `column`), computed from the window's frame: the view is the
    /// content view, flipped, so row 0 is at the top of the content rect.
    private static func expectedRect(_ harness: GridInputHarness, row: Int, column: Int) -> NSRect {
        let metrics = harness.view.renderer.metrics
        let content = harness.window.contentRect(forFrameRect: harness.window.frame)
        return NSRect(
            x: content.minX + CGFloat(column) * metrics.cellWidth,
            y: content.maxY - CGFloat(row + 1) * metrics.cellHeight,
            width: metrics.cellWidth,
            height: metrics.cellHeight
        )
    }

    @Test func rectIsTheCursorCellOnScreen() throws {
        let harness = try GridInputHarness()
        harness.window.setFrameOrigin(NSPoint(x: 200, y: 300))
        harness.feed("\u{1B}[3;5H")
        var actual = NSRange(location: 0, length: 0)
        let range = NSRange(location: 0, length: 0)
        let rect = harness.view.firstRect(forCharacterRange: range, actualRange: &actual)
        #expect(rect == Self.expectedRect(harness, row: 2, column: 4))
        #expect(actual == range)
    }

    @Test func rectMovesPastMarkedTextBeforeTheRangeStart() throws {
        let harness = try GridInputHarness()
        harness.window.setFrameOrigin(NSPoint(x: 200, y: 300))
        harness.feed("\u{1B}[3;5H")
        harness.view.setMarkedText(
            "ab", selectedRange: NSRange(location: 2, length: 0), replacementRange: GridInputHarness.noReplacement
        )
        let rect = harness.view.firstRect(forCharacterRange: NSRange(location: 1, length: 1), actualRange: nil)
        #expect(rect == Self.expectedRect(harness, row: 2, column: 5))
    }
}
