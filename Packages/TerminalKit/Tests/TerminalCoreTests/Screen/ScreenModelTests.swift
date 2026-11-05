@testable import TerminalCore
import Testing

/// Cell layout, size clamping, dirty tracking, the cluster-table bound and the unhandled counter.
struct ScreenModelTests {
    private typealias Input = ScreenInput

    @Test func cellStrideIsAtMostSixteenBytes() {
        #expect(MemoryLayout<TerminalCell>.stride <= 16)
    }

    @Test func blankCellIsADefaultStyleSpace() {
        let blank = TerminalCell.blank
        #expect(blank.scalar == " ")
        #expect(blank.width == .narrow)
        #expect(blank.styleID == 0)
        #expect(blank.linkID == 0)
        #expect(!blank.isCluster)
    }

    @Test func sizeIsClampedToTheLimits() {
        let tiny = TerminalScreen(columns: 0, rows: -5)
        #expect(tiny.columns == 1)
        #expect(tiny.rows == 1)
        let huge = TerminalScreen(columns: 100_000, rows: 100_000)
        #expect(huge.columns == TerminalLimits.maxColumns)
        #expect(huge.rows == TerminalLimits.maxRows)
        #expect(huge.row(at: huge.rows - 1).cells.count == TerminalLimits.maxColumns)
    }

    @Test func newScreenNeedsAFullRedrawOnce() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        #expect(emulator.takeChanges() == TerminalScreenChanges(needsFullRedraw: true))
        #expect(emulator.takeChanges() == TerminalScreenChanges())
    }

    @Test func cupAndPrintMarksExactlyOneRow() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        _ = emulator.takeChanges()
        emulator.feed(Input.csi("3;2H") + Input.text("hi"))
        #expect(emulator.takeChanges() == TerminalScreenChanges(dirtyRows: [2]))
    }

    @Test func lfAtBottomScrollsUpAndMarksTheNewRow() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.csi("4;1H"))
        _ = emulator.takeChanges()
        emulator.feed(Input.lf)
        #expect(emulator.takeChanges() == TerminalScreenChanges(dirtyRows: [3], scrolledUp: 1, scrollbackLinesAdded: 1))
    }

    @Test func scrollShiftsEarlierDirtyRowsUp() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        _ = emulator.takeChanges()
        emulator.feed(Input.csi("2;1H") + Input.text("x") + Input.csi("4;1H") + Input.lf)
        #expect(emulator.takeChanges() == TerminalScreenChanges(
            dirtyRows: [0, 3],
            scrolledUp: 1,
            scrollbackLinesAdded: 1
        ))
    }

    @Test func takeChangesClears() {
        var emulator = TerminalEmulator(columns: 10, rows: 4)
        emulator.feed(Input.text("abc") + Input.csi("4;1H") + Input.lf + Input.lf)
        let first = emulator.takeChanges()
        #expect(first.scrolledUp == 2)
        #expect(!first.dirtyRows.isEmpty)
        #expect(emulator.takeChanges() == TerminalScreenChanges())
    }

    @Test func scrollDownMarksTheRegionInsteadOfScrolledUp() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        _ = emulator.takeChanges()
        emulator.feed(Input.csi("T"))
        #expect(emulator.takeChanges() == TerminalScreenChanges(dirtyRows: [0, 1, 2]))
    }

    @Test func clusterTableStaysWithinTheColumnCount() {
        var emulator = TerminalEmulator(columns: 4, rows: 2)
        let cycle = Input.text("e\u{301}") + Input.cr
        for _ in 0 ..< 10000 {
            emulator.feed(cycle)
            #expect(emulator.screen.row(at: 0).clusters.count <= 4)
        }
        #expect(emulator.screen.characters(atRow: 0, column: 0) == ["e", "\u{301}"])
    }

    @Test func clusterTableCompactionKeepsLiveClusters() {
        var emulator = TerminalEmulator(columns: 3, rows: 1)
        emulator.feed(Input.text("a\u{301}b\u{302}"))
        for _ in 0 ..< 10 {
            emulator.feed(Input.csi("3G") + Input.text("c\u{303}"))
        }
        let row = emulator.screen.row(at: 0)
        #expect(row.clusters.count <= 3)
        #expect(row.characters(at: 0) == ["a", "\u{301}"])
        #expect(row.characters(at: 1) == ["b", "\u{302}"])
        #expect(row.characters(at: 2) == ["c", "\u{303}"])
    }

    @Test func unhandledSequencesAreCounted() {
        var emulator = TerminalEmulator(columns: 10, rows: 2)
        emulator.feed(Input.csi(">4;1m"))
        emulator.feed(Input.esc("="))
        emulator.feed(FixtureBytes.osc + Input.text("0;t") + FixtureBytes.bel)
        emulator.feed(FixtureBytes.dcs + Input.text("q") + FixtureBytes.st)
        emulator.feed(Input.csi("?1000h") + Input.csi("?7;1000h") + Input.csi("1;2;3;4;5T") + Input.csi("5J"))
        emulator.feed(Input.csi("3K") + Input.csi("2 q") + Input.csi(">c") + Input.csi("h"))
        // Since T7: ESC =, ?1000, DECSCUSR and DA2 are handled; `CSI > 4;1 m` and `DCS q` are ignored. Left: OSC 0
        // (round B), the 5-parameter T, ED 5, EL 3 and `CSI h` without a mode.
        #expect(emulator.screen.unhandledSequenceCount == 5)
        #expect(emulator.screen.ignoredSequenceCount == 2)
    }

    @Test func handledSequencesAreNotCounted() {
        var emulator = TerminalEmulator(columns: 10, rows: 2)
        emulator.feed(Input.csi("?7;25h") + Input.csi("4;20l") + Input.csi("3J") + Input.csi("?2K") + Input.csi("b"))
        emulator.feed(Input.csi("H") + Input.csi("2T") + Input.csi("S") + Input.csi("X"))
        #expect(emulator.screen.unhandledSequenceCount == 0)
    }

    @Test func belIsCountedAndOtherC0IsIgnored() {
        var emulator = TerminalEmulator(columns: 10, rows: 2)
        emulator.feed([0x07, 0x00, 0x05, 0x0E, 0x0F, 0x07] + Input.text("a"))
        #expect(emulator.screen.bellCount == 2)
        #expect(emulator.screen.unhandledSequenceCount == 0)
        #expect(emulator.screen.cursor == TerminalCursorPosition(row: 0, column: 1))
    }

    @Test func rowEqualityIgnoresClusterPlacement() {
        var first = TerminalEmulator(columns: 3, rows: 1)
        first.feed(Input.text("e\u{301}"))
        var second = TerminalEmulator(columns: 3, rows: 1)
        second.feed(Input.text("x\u{302}") + Input.cr + Input.text("e\u{301}"))
        #expect(second.screen.row(at: 0).clusters.count == 2)
        #expect(first.screen.row(at: 0) == second.screen.row(at: 0))
        #expect(first.screen.row(at: 0).text(of: first.screen.row(at: 0).cells[0]) == "e\u{301}")
    }
}
