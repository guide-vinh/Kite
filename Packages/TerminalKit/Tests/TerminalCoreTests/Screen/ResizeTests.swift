@testable import TerminalCore
import Testing

/// Resize without reflow (brief T4 round B item 8): golden snapshots after feed, resize, feed; plus the state the
/// snapshot does not show (saved cursors, tab stops, the other screen).
struct ResizeTests {
    private typealias Input = ScreenInput

    @Test func smallerDropsTopRowsToKeepCursorAndCutsWidePair() {
        // Rows 1–3, then `abc中` with 中 in columns 4–5 and the cursor in column 6 of row 4.
        let before = Input.numberedRows(3) + Input.crlf + Input.text("abc中") + Input.csi("2;3r") + Input.csi("4;6H")
        check("resize-smaller-cursor-clamped-wide-cut", columns: 6, rows: 4, before, to: (4, 2), after: [])
    }

    @Test func smallerDropsBottomRowsWhenCursorFits() {
        check(
            "resize-smaller-drops-bottom",
            columns: 5,
            rows: 4,
            Input.numberedRows(4) + Input.csi("1;1H"),
            to: (5, 2),
            after: []
        )
    }

    @Test func largerPadsAndPendingWrapMovesRight() {
        check("resize-larger-pads", columns: 3, rows: 2, Input.text("abc"), to: (6, 3), after: Input.text("d"))
    }

    @Test func smallerKeepsPendingWrapOnTheNewLastColumn() {
        check(
            "resize-smaller-keeps-pending-wrap",
            columns: 6,
            rows: 2,
            Input.text("abcdef"),
            to: (3, 2),
            after: Input.text("x")
        )
    }

    @Test func keepsTabStopsAndAddsDefaultsInNewColumns() {
        let before = Input.csi("3g") + Input.csi("5G") + Input.esc("H")
        let after = Input.cr + Input.ht + Input.text("a") + Input.ht + Input.text("b")
        check("resize-keeps-tab-stops-adds-defaults", columns: 10, rows: 1, before, to: (20, 1), after: after)
    }

    @Test func resizesBothScreensAndClampsSavedCursor() {
        let before = Input.text("abcdef") + Input.csi("?1049h") + Input.text("XYZ")
        check("resize-both-screens", columns: 6, rows: 2, before, to: (3, 2), after: Input.csi("?1049l"))
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        emulator.feed(before)
        emulator.resize(columns: 3, rows: 2)
        #expect(emulator.screen.inactiveSavedCursor?.position == TerminalCursorPosition(row: 0, column: 2))
        #expect(emulator.screen.inactiveSavedCursor?.isWrapPending == true)
        // The alternate screen had `X` in column 6 (clearing it ended the pending wrap) and `YZ` on row 2; the
        // crop to 3 columns drops `X` and keeps the row's soft-wrap mark.
        #expect(emulator.screen.row(at: 0).cells.allSatisfy { $0 == TerminalCell.blank })
        #expect(emulator.screen.row(at: 0).isSoftWrapped)
        #expect(emulator.screen.characters(atRow: 1, column: 1) == ["Z"])
    }

    @Test func narrowingCompactsTheClusterTable() {
        var emulator = TerminalEmulator(columns: 10, rows: 1)
        emulator.feed(Input.text(String(repeating: "e\u{301}", count: 10)))
        #expect(emulator.screen.row(at: 0).clusters.count == 10)
        emulator.resize(columns: 3, rows: 1)
        let row = emulator.screen.row(at: 0)
        #expect(row.clusters.count <= 3)
        #expect((0 ..< 3).allSatisfy { row.characters(at: $0) == ["e", "\u{301}"] })
    }

    @Test func clampsToTheLimitsAndNeedsAFullRedraw() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        _ = emulator.takeChanges()
        emulator.resize(columns: 10, rows: 4)
        #expect(emulator.takeChanges() == TerminalScreenChanges())
        emulator.resize(columns: 0, rows: 100_000)
        #expect(emulator.screen.columns == 1)
        #expect(emulator.screen.rows == TerminalLimits.maxRows)
        #expect(emulator.takeChanges().needsFullRedraw)
    }

    /// Feeds `before` into a `columns` × `rows` emulator, resizes to `size`, feeds `after`, and compares the
    /// snapshot with the golden `name`.
    private func check(
        _ name: String,
        columns: Int,
        rows: Int,
        _ before: [UInt8],
        to size: (columns: Int, rows: Int),
        after: [UInt8],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        var emulator = TerminalEmulator(columns: columns, rows: rows)
        emulator.feed(before)
        emulator.resize(columns: size.columns, rows: size.rows)
        emulator.feed(after)
        ScreenGolden.check(TerminalScreenSnapshot.text(of: emulator.screen), name: name, sourceLocation: sourceLocation)
    }
}
