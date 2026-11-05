import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `accessibilitySelectedText()` is what Copy puts on the pasteboard for the selection's visible part (brief T14
/// Part 2): a real view fed through its engine, compared with a real `copy(_:)` into the harness's private
/// pasteboard. `accessibilitySelectedTextRange()` stays a range in the value: one longer per soft wrap.
@MainActor
struct GridAccessibilitySelectedTextTests {
    /// Selects from `start` up to `end` (caret boundaries, `.character`), absolute lines.
    private static func select(
        _ harness: GridMouseHarness, from start: TerminalTextPosition, to end: TerminalTextPosition
    ) {
        let reader = harness.engine.reader()
        var selection = TerminalSelection.begin(at: start, granularity: .character, in: reader)
        selection.extend(to: end, in: reader)
        harness.view.setSelection(selection)
    }

    /// What a real Copy of the current selection puts on the pasteboard.
    private static func copied(_ harness: GridMouseHarness) -> String? {
        harness.pasteboard.clearContents()
        harness.view.copy(nil)
        return harness.pasteboard.string(forType: .string)
    }

    private static func position(_ harness: GridMouseHarness, row: Int, column: Int) -> TerminalTextPosition {
        TerminalTextPosition(line: harness.view.viewport.topLine + row, column: column)
    }

    @Test func aSoftWrapIsJoinedAsCopyJoinsIt() throws {
        let harness = try GridMouseHarness()
        let columns = harness.gridColumns
        harness.feed(String(repeating: "a", count: columns - 3) + "bcdefgh")
        Self.select(
            harness, from: Self.position(harness, row: 0, column: columns - 5),
            to: Self.position(harness, row: 1, column: 4)
        )
        let copied = try #require(Self.copied(harness))
        #expect(copied == "aabcdefgh")
        #expect(harness.view.accessibilitySelectedText() == copied, "no newline at the soft wrap")
        let range = harness.view.accessibilitySelectedTextRange()
        #expect(range.length == copied.utf16.count + 1, "the value has a newline at the wrap")
        let value = try #require(harness.view.accessibilityValue() as? NSString)
        #expect(value.substring(with: range) == "aabcd\nefgh")
    }

    @Test func aHardNewlineIsKept() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello world\r\nsecond line")
        Self.select(
            harness, from: Self.position(harness, row: 0, column: 6), to: Self.position(harness, row: 1, column: 6)
        )
        let copied = try #require(Self.copied(harness))
        #expect(copied == "world\nsecond")
        #expect(harness.view.accessibilitySelectedText() == copied)
        #expect(harness.view.accessibilitySelectedTextRange() == NSRange(location: 6, length: 12))
    }

    /// Copy trims blanks where the selection reaches a line's end at a hard break, keeps blanks inside the
    /// selection, and keeps a soft-wrapped row's blanks (the value drops them).
    @Test func trailingBlanksAreHandledAsCopyHandlesThem() throws {
        let harness = try GridMouseHarness()
        let columns = harness.gridColumns
        harness.feed("ab   \r\ncd\r\n" + String(repeating: "x", count: columns - 2) + "    yz")
        Self.select(
            harness, from: Self.position(harness, row: 0, column: 0), to: Self.position(harness, row: 1, column: 2)
        )
        #expect(Self.copied(harness) == "ab\ncd")
        #expect(harness.view.accessibilitySelectedText() == "ab\ncd")
        Self.select(
            harness, from: Self.position(harness, row: 0, column: 0), to: Self.position(harness, row: 0, column: 4)
        )
        #expect(Self.copied(harness) == "ab  ")
        #expect(harness.view.accessibilitySelectedText() == "ab  ")
        Self.select(
            harness, from: Self.position(harness, row: 2, column: columns - 3),
            to: Self.position(harness, row: 3, column: 4)
        )
        let wrapped = try #require(Self.copied(harness))
        #expect(wrapped == "x    yz")
        #expect(harness.view.accessibilitySelectedText() == wrapped)
    }

    @Test func aSelectionFromTheScrollbackGivesOnlyItsVisiblePart() throws {
        let harness = try GridMouseHarness()
        let rows = harness.gridRows
        harness.feed((0 ..< rows + 6).map { "line \($0)" }.joined(separator: "\r\n"))
        Self.select(
            harness, from: Self.position(harness, row: -4, column: 0), to: Self.position(harness, row: 1, column: 6)
        )
        let whole = try #require(Self.copied(harness))
        #expect(whole == "line 2\nline 3\nline 4\nline 5\nline 6\nline 7")
        let visible = harness.view.accessibilitySelectedText()
        Self.select(
            harness, from: Self.position(harness, row: 0, column: 0), to: Self.position(harness, row: 1, column: 6)
        )
        let copiedVisible = try #require(Self.copied(harness))
        #expect(copiedVisible == "line 6\nline 7")
        #expect(visible == copiedVisible)
    }
}
