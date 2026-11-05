@testable import TerminalCore
import Testing

/// `TerminalScrollbackLine.displayRow(columns:)` and `TerminalBufferReader.displayRow(_:)` (brief T11 A3): a styled,
/// linked, wide + cluster row comes back from the scrollback drawn exactly like the screen row it was.
struct DisplayRowTests {
    private typealias Input = ScreenInput
    private typealias Probe = BufferProbe

    private static let uri = "https://example.test/a"

    /// Bold red `a`, a linked `中`, `e` + U+0301, a linked 👍🏽 (as stored), then a blue-background blank.
    private static let styledRow: [UInt8] = Input.csi("1;31m") + Input.text("a")
        + FixtureBytes.osc + Input.text("8;;\(uri)") + FixtureBytes.st + Input.text("中")
        + FixtureBytes.osc + Input.text("8;;") + FixtureBytes.st
        + Input.csi("m") + Input.text("e\u{301}")
        + FixtureBytes.osc + Input.text("8;id=t;\(uri)") + FixtureBytes.st + Input.text("👍🏽")
        + FixtureBytes.osc + Input.text("8;;") + FixtureBytes.st
        + Input.csi("44m") + Input.text(" ") + Input.csi("m")

    /// Per column of `row` 0 of `emulator`'s screen: characters, width, style and link.
    private static func screenCells(_ emulator: TerminalEmulator) -> [CellFacts] {
        let row = emulator.screen.row(at: 0)
        return (0 ..< row.columns).map { column in
            let cell = row.cells[column]
            return CellFacts(
                characters: row.characters(at: column),
                width: cell.width,
                style: emulator.style(of: cell),
                link: emulator.hyperlink(for: cell.linkID)
            )
        }
    }

    private static func displayCells(_ display: TerminalDisplayRow) -> [CellFacts] {
        (0 ..< display.row.columns).map { column in
            CellFacts(
                characters: display.row.characters(at: column),
                width: display.row.cells[column].width,
                style: display.style(at: column),
                link: display.hyperlink(at: column)
            )
        }
    }

    @Test func styledLinkedWideClusterRowRoundTripsThroughTheScrollback() throws {
        var emulator = Probe.emulator(columns: 10, rows: 2, Self.styledRow)
        let expected = Self.screenCells(emulator)
        #expect(expected[0].style.foreground == .indexed(1))
        #expect(expected[1].link?.uri == Self.uri)
        #expect(expected[2].width == .wideTail)
        #expect(expected[3].characters == ["e", "\u{301}"])
        // 👍🏽 as the screen stores it: the skin-tone modifier is not joined, so it takes the next wide cell.
        #expect(expected[4].characters == ["👍"])
        #expect(expected[5].width == .wideTail)
        #expect(expected[6].characters == ["\u{1F3FD}"])
        #expect(expected[8].style.background == .indexed(4))
        #expect(expected[4].link == TerminalHyperlink(uri: Self.uri, id: "t"))
        let screenDisplay = try #require(Probe.reader(emulator).displayRow(0))
        #expect(Self.displayCells(screenDisplay) == expected)
        emulator.feed(Input.crlf + Input.crlf)
        #expect(emulator.scrollbackCount == 1)
        let display = emulator.scrollbackLine(at: 0).displayRow(columns: 10)
        #expect(Self.displayCells(display) == expected)
        #expect(Probe.reader(emulator).displayRow(0) == display)
    }

    @Test func localIDsAreDenseAndZeroIsDefaultAndNoLink() {
        let emulator = Probe.emulator(columns: 10, rows: 1, Self.styledRow + Input.crlf)
        let display = emulator.scrollbackLine(at: 0).displayRow(columns: 10)
        #expect(display.styles[TerminalCell.defaultStyleID] == .default)
        #expect(Set(display.styles.keys) == Set(0 ..< UInt32(display.styles.count)))
        #expect(display.styles.count == 3)
        #expect(display.links[TerminalCell.noLinkID] == nil)
        #expect(Set(display.links.keys) == [1, 2])
        #expect(display.row.cells[9].styleID == TerminalCell.defaultStyleID)
        #expect(display.row.cells[9].linkID == TerminalCell.noLinkID)
    }

    @Test func softWrapAndPaddingMarksAreKept() {
        let emulator = Probe.emulator(columns: 4, rows: 1, Input.text("abc中") + Input.crlf)
        let display = emulator.scrollbackLine(at: 0).displayRow(columns: 4)
        #expect(display.row.isSoftWrapped)
        #expect(display.row.hasWrapPadding)
        #expect(display.row.characters(at: 2) == ["c"])
    }

    @Test func narrowerColumnsCropAndBlankACutWideCharacter() {
        let emulator = Probe.emulator(columns: 6, rows: 1, Input.text("ab中x") + Input.crlf)
        let display = emulator.scrollbackLine(at: 0).displayRow(columns: 3)
        #expect(display.row.columns == 3)
        #expect(display.row.characters(at: 2) == [" "])
        #expect(display.row.cells[2].width == .narrow)
        let wider = emulator.scrollbackLine(at: 0).displayRow(columns: 8)
        #expect(wider.row.columns == 8)
        #expect(wider.row.characters(at: 4) == ["x"])
        #expect(wider.row.characters(at: 7) == [" "])
    }

    @Test func emptyLineGivesBlankDefaultRow() {
        let display = TerminalScrollbackLine().displayRow(columns: 3)
        #expect(display.row == TerminalRow(columns: 3))
        #expect(display.styles == [TerminalCell.defaultStyleID: .default])
        #expect(display.links.isEmpty)
    }
}

/// What a cell shows, for comparing a screen row with a display row.
private struct CellFacts: Equatable {
    var characters: [Unicode.Scalar]
    var width: TerminalCellWidth
    var style: TerminalStyle
    var link: TerminalHyperlink?
}
