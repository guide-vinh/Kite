import Foundation
import TerminalCore
import Testing

/// `TerminalSelection.isAffected` (brief T11 A6, ADR 0031 D7): a selection survives output until the selected lines
/// change, are dropped or the screen is redrawn whole.
struct SelectionChangesTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    /// An 8 × 4 emulator showing rows 1–4 with row "2" (line 1) selected, changes already taken.
    private static func selectedSecondRow() -> (TerminalEmulator, TerminalSelection) {
        var emulator = Probe.emulator(columns: 8, rows: 4, Input.numberedRows(4))
        _ = emulator.takeChanges()
        let reader = Probe.reader(emulator)
        let selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: 1, column: 0),
            granularity: .line,
            in: reader
        )
        return (emulator, selection)
    }

    private static func isAffected(
        _ selection: TerminalSelection,
        after bytes: [UInt8],
        in emulator: inout TerminalEmulator
    ) -> Bool {
        emulator.feed(bytes)
        let changes = emulator.takeChanges()
        return selection.isAffected(by: changes, in: Probe.reader(emulator))
    }

    @Test func outputOnOtherRowsKeepsTheSelection() {
        var (emulator, selection) = Self.selectedSecondRow()
        #expect(!Self.isAffected(selection, after: Input.text("x"), in: &emulator))
        #expect(!Self.isAffected(selection, after: Input.csi("1;1H") + Input.text("y"), in: &emulator))
    }

    @Test func rewritingASelectedRowAffectsIt() {
        var (emulator, selection) = Self.selectedSecondRow()
        #expect(Self.isAffected(selection, after: Input.csi("2;1H") + Input.text("z"), in: &emulator))
    }

    @Test func scrollingKeepsTheSelectionUntilItsLineIsDropped() {
        var (emulator, selection) = Self.selectedSecondRow()
        // Two more lines: line 1 ("2") moves into the scrollback with its number.
        #expect(!Self.isAffected(
            selection,
            after: Input.crlf + Input.text("5") + Input.crlf + Input.text("6"),
            in: &emulator
        ))
        let reader = Probe.reader(emulator)
        #expect(TerminalSelectionText.text(of: selection, in: reader) == "2")
    }

    @Test func droppedLinesAffectIt() {
        var emulator = Probe.emulator(columns: 8, rows: 2, lineCap: 2, Input.numberedRows(4))
        _ = emulator.takeChanges()
        let selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: 0, column: 0),
            granularity: .line,
            in: Probe.reader(emulator)
        )
        #expect(!Self.isAffected(selection, after: [], in: &emulator))
        #expect(Self.isAffected(selection, after: Input.crlf + Input.text("5"), in: &emulator))
    }

    @Test func eraseScrollbackAffectsASelectionInTheScrollback() {
        var emulator = Probe.emulator(columns: 8, rows: 2, Input.numberedRows(4))
        _ = emulator.takeChanges()
        let reader = Probe.reader(emulator)
        let inScrollback = TerminalSelection.begin(
            at: TerminalTextPosition(line: 1, column: 0),
            granularity: .line,
            in: reader
        )
        let onScreen = TerminalSelection.begin(
            at: TerminalTextPosition(line: 3, column: 0),
            granularity: .line,
            in: reader
        )
        emulator.feed(Input.csi("3J"))
        let changes = emulator.takeChanges()
        #expect(changes.scrollbackCleared)
        #expect(inScrollback.isAffected(by: changes, in: Probe.reader(emulator)))
        #expect(!onScreen.isAffected(by: changes, in: Probe.reader(emulator)))
    }

    @Test func fullRedrawAffectsIt() {
        var (emulator, selection) = Self.selectedSecondRow()
        #expect(Self.isAffected(selection, after: Input.csi("?1049h"), in: &emulator))
    }

    @Test func explicitNumbers() {
        let (_, selection) = Self.selectedSecondRow()
        let dirty = TerminalScreenChanges(dirtyRows: IndexSet(integer: 1))
        #expect(selection.isAffected(by: dirty, screenFirstLine: 0, firstLineNumber: 0))
        #expect(!selection.isAffected(by: dirty, screenFirstLine: 5, firstLineNumber: 0))
        #expect(!selection.isAffected(by: TerminalScreenChanges(scrolledUp: 3), screenFirstLine: 0, firstLineNumber: 0))
        #expect(selection.isAffected(by: TerminalScreenChanges(), screenFirstLine: 9, firstLineNumber: 2))
        #expect(selection.isAffected(
            by: TerminalScreenChanges(needsFullRedraw: true),
            screenFirstLine: 0,
            firstLineNumber: 0
        ))
    }
}
