import Foundation
import TerminalCore
import Testing

/// `TerminalSelectionSnapshot` (brief KE-A): a selection is kept while its selected characters are unchanged, and a
/// check reads only the selected lines that may have changed.
struct SelectionSnapshotTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    /// An 8 × 4 emulator showing rows 1–4 with row "2" (line 1) selected, changes already taken.
    private static func selectedSecondRow() -> (TerminalEmulator, TerminalSelectionSnapshot) {
        var emulator = Probe.emulator(columns: 8, rows: 4, Input.numberedRows(4))
        _ = emulator.takeChanges()
        let reader = Probe.reader(emulator)
        let selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: 1, column: 0), granularity: .line, in: reader
        )
        return (emulator, TerminalSelectionSnapshot(selection: selection, reader: reader))
    }

    private static func check(
        _ snapshot: inout TerminalSelectionSnapshot, after bytes: [UInt8], in emulator: inout TerminalEmulator
    ) -> TerminalSelectionVerdict {
        emulator.feed(bytes)
        let changes = emulator.takeChanges()
        let reader = Probe.reader(emulator)
        return snapshot.check(
            after: changes.needsFullRedraw ? nil : changes.dirtyRows,
            scrollbackCleared: changes.scrollbackCleared,
            on: TerminalSelectionScreen(reader: reader),
            reader: { reader }
        )
    }

    @Test func identicalRewriteKeepsIt() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        let rewrite = Input.csi("2;1H") + Input.csi("2K") + Input.text("2")
        #expect(Self.check(&snapshot, after: rewrite, in: &emulator) == .kept)
        #expect(snapshot.linesRead == 1)
    }

    @Test func changedTextClearsIt() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        #expect(Self.check(&snapshot, after: Input.csi("2;1H") + Input.text("z"), in: &emulator) == .textChanged)
    }

    @Test func outputOnOtherRowsReadsNothing() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        #expect(Self.check(&snapshot, after: Input.csi("4;1H") + Input.text("x"), in: &emulator) == .kept)
        #expect(snapshot.linesRead == 0)
    }

    /// A row edited and scrolled out in one batch is not dirty; it is read once when it leaves the screen.
    @Test func lineEditedThenScrolledOutClearsIt() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        let bytes = Input.csi("2;1H") + Input.text("z") + Input.csi("4;1H") + Input.crlf + Input.crlf
        #expect(Self.check(&snapshot, after: bytes, in: &emulator) == .textChanged)
    }

    @Test func unchangedLineInTheScrollbackIsReadOnce() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        let scroll = Input.csi("4;1H") + Input.crlf + Input.crlf
        #expect(Self.check(&snapshot, after: scroll, in: &emulator) == .kept)
        #expect(snapshot.linesRead == 1)
        #expect(Self.check(&snapshot, after: Input.crlf, in: &emulator) == .kept)
        #expect(snapshot.linesRead == 0)
    }

    @Test func screenSwitchClearsIt() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        #expect(Self.check(&snapshot, after: Input.csi("?1049h"), in: &emulator) == .removed)
    }

    @Test func eraseScrollbackClearsItOnceItsLineIsThere() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        let scroll = Input.csi("4;1H") + Input.crlf + Input.crlf
        #expect(Self.check(&snapshot, after: scroll, in: &emulator) == .kept)
        #expect(Self.check(&snapshot, after: Input.csi("3J"), in: &emulator) == .removed)
    }

    /// A changed line keeps its stored text (fix round 1): the rewrite that follows in another read is kept.
    @Test func changedTextKeepsTheStoredTextForTheNextCheck() {
        var (emulator, snapshot) = Self.selectedSecondRow()
        #expect(Self.check(&snapshot, after: Input.csi("2;1H") + Input.csi("2K"), in: &emulator) == .textChanged)
        #expect(Self.check(&snapshot, after: Input.csi("2;1H") + Input.text("2"), in: &emulator) == .kept)
    }
}
