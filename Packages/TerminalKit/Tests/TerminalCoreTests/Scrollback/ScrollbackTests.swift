@testable import TerminalCore
import Testing

/// Scrollback behaviour the goldens do not show (brief T6 item 7): the line read API, resize, change tracking and
/// the setting's clamping.
struct ScrollbackTests {
    private typealias Input = ScreenInput

    @Test func lineAPIReadsCharactersWidthsStylesAndTheWrapMark() {
        var emulator = TerminalEmulator(columns: 6, rows: 1)
        emulator
            .feed(Input.csi("31m") + Input.text("中e\u{301}") + Input.csi("0;44m") + Input.text(" ") + Input.csi("m"))
        emulator.feed(Input.text("xy") + Input.text("z"))
        #expect(emulator.scrollbackCount == 1)
        let line = emulator.scrollbackLine(at: 0)
        #expect(line.columns == 6)
        #expect(line.isSoftWrapped)
        #expect(line.characters(at: 0) == ["中"])
        #expect(line.width(at: 0) == .wideHead)
        #expect(line.width(at: 1) == .wideTail)
        #expect(line.characters(at: 1) == [" "])
        #expect(line.characters(at: 2) == ["e", "\u{301}"])
        #expect(line.style(at: 1).foreground == .indexed(1))
        #expect(line.style(at: 2).foreground == .indexed(1))
        #expect(line.style(at: 3) == TerminalStyle(background: .indexed(4)))
        #expect(line.style(at: 4) == .default)
        #expect(line.characters(at: 4) == ["x"])
        #expect(line.characters(at: 99) == [" "])
        #expect(line.width(at: -1) == .narrow)
        #expect(line.style(at: 99) == .default)
        #expect(emulator.scrollbackLine(at: 5) == TerminalScrollbackLine())
        #expect(emulator.scrollbackLine(at: -1).columns == 0)
    }

    @Test func blankDefaultLineIsStoredEmpty() {
        var emulator = TerminalEmulator(columns: 6, rows: 1)
        emulator.feed(Input.lf)
        #expect(emulator.scrollbackCount == 1)
        #expect(emulator.scrollbackLine(at: 0) == TerminalScrollbackLine())
    }

    @Test func resizeDroppingTopRowsAddsThem() {
        var emulator = TerminalEmulator(columns: 6, rows: 4)
        emulator.feed(Input.numberedRows(4))
        _ = emulator.takeChanges()
        emulator.resize(columns: 6, rows: 2)
        #expect(emulator.scrollbackCount == 2)
        #expect(emulator.scrollbackLine(at: 0).characters(at: 0) == ["1"])
        #expect(emulator.scrollbackLine(at: 1).characters(at: 0) == ["2"])
        #expect(emulator.takeChanges().scrollbackLinesAdded == 2)
        // Shrinking with the cursor near the top drops bottom rows only.
        emulator.feed(Input.csi("1;1H"))
        emulator.resize(columns: 6, rows: 1)
        #expect(emulator.scrollbackCount == 2)
    }

    @Test func resizeOnTheAlternateScreenAddsTheNormalScreensRows() {
        var emulator = TerminalEmulator(columns: 6, rows: 3)
        emulator.feed(Input.numberedRows(3) + Input.csi("?1049h") + Input.csi("3;1H"))
        emulator.resize(columns: 6, rows: 2)
        #expect(emulator.scrollbackCount == 1)
        #expect(emulator.scrollbackLine(at: 0).characters(at: 0) == ["1"])
    }

    @Test func changesReportAddedLinesAndClears() {
        var emulator = TerminalEmulator(columns: 6, rows: 2)
        _ = emulator.takeChanges()
        emulator.feed(Input.lf + Input.lf + Input.lf)
        var changes = emulator.takeChanges()
        #expect(changes.scrolledUp == 2)
        #expect(changes.scrollbackLinesAdded == 2)
        #expect(!changes.scrollbackCleared)
        emulator.feed(Input.lf + Input.csi("3J") + Input.lf)
        changes = emulator.takeChanges()
        #expect(changes.scrollbackCleared)
        #expect(changes.scrollbackLinesAdded == 1)
        #expect(emulator.scrollbackCount == 1)
        #expect(emulator.takeChanges() == TerminalScreenChanges())
        emulator.feed(Input.esc("c"))
        changes = emulator.takeChanges()
        #expect(changes.scrollbackCleared)
        #expect(emulator.scrollbackCount == 0)
    }

    @Test func partialRegionWithTopAtFirstRowAddsButDoesNotReportScrolledUp() {
        var emulator = TerminalEmulator(columns: 6, rows: 4)
        emulator.feed(Input.csi("1;2r") + Input.csi("2;1H"))
        _ = emulator.takeChanges()
        emulator.feed(Input.lf)
        let changes = emulator.takeChanges()
        #expect(changes.scrolledUp == 0)
        #expect(changes.scrollbackLinesAdded == 1)
        #expect(changes.dirtyRows == [0, 1])
    }

    @Test(arguments: [(0, 1000), (999, 1000), (1000, 1000), (5000, 5000), (100_000, 100_000), (100_001, 100_000)])
    func lineSettingIsClamped(setting: Int, expected: Int) {
        #expect(TerminalEmulator(columns: 4, rows: 2, scrollbackLines: setting).screen.scrollbackLineCap == expected)
    }

    @Test func defaultLineCapComesFromTheDefaults() {
        let emulator = TerminalEmulator(columns: 4, rows: 2)
        #expect(emulator.screen.scrollbackLineCap == TerminalDefaults.scrollbackLines)
        #expect(emulator.screen.scrollback.byteCap == TerminalLimits.maxScrollbackBytes)
    }

    @Test func risKeepsTheCaps() {
        var emulator = TerminalEmulator(
            columns: 4,
            rows: 2,
            scrollbackLineCap: 7,
            maxScrollbackBytes: 900,
            maxStyles: 3
        )
        emulator.feed(Input.esc("c"))
        #expect(emulator.screen.scrollback.lineCap == 7)
        #expect(emulator.screen.scrollback.byteCap == 900)
        #expect(emulator.screen.styles.maxCount == 3)
    }
}
