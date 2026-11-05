@testable import TerminalCore
import Testing

/// Round B3 of brief T17: a scrollback line stored in one allocation (narrowed scalars, packed style runs) reads back
/// every cell of the row it was made from (characters, clusters, widths, styles, links, wrap marks), for every line
/// shape and for seeded random rows; the parts unpacked from a line pack back into an equal line.
struct ScrollbackLineStorageTests {
    private static let columns = 12
    private static let randomColumns = 30
    private static let randomRows = 3
    private static let randomLines = 150
    private static let maxPiecesPerLine = 14
    private static let seed: UInt64 = 0x5C40_11B3

    private static func link(_ uri: String) -> [UInt8] {
        OSCInput.st("8;;" + uri)
    }

    private static let shapes: [(String, [UInt8])] = [
        ("empty", []),
        ("plain", ScreenInput.text("hello world")),
        (
            "styled",
            ScreenInput.csi("1;38;2;9;8;7m") + ScreenInput.text("ab") + ScreenInput.csi("m") + ScreenInput.text("c")
        ),
        ("latin1", ScreenInput.text("caf\u{E9} \u{FF}")),
        ("vietnamese", ScreenInput.csi("4:3;58;5;2m") + ScreenInput.text("Việt Nam ặ")),
        ("wide", ScreenInput.text("中文ab")),
        ("cluster", ScreenInput.text("e\u{301}x\u{1EA0}\u{302}")),
        ("emoji", ScreenInput.csi("48;5;200m") + ScreenInput.text("😀a")),
        (
            "link",
            ScreenInput.text("x") + link("https://a.invalid/") + ScreenInput.text("ab") + link("") + ScreenInput
                .text("y")
        ),
        ("soft-wrap", ScreenInput.text("abcdefghijklmnop")),
        ("wrap-padding", ScreenInput.text("abcdefghijk中")),
        ("styled-blanks", ScreenInput.text("ab") + ScreenInput.csi("41m") + ScreenInput.csi("K")),
    ]

    @Test(arguments: shapes)
    func everyShapeReadsBackItsRow(shape: (name: String, input: [UInt8])) {
        var emulator = TerminalEmulator(columns: Self.columns, rows: 2)
        emulator.feed(shape.input)
        let row = emulator.screen.row(at: 0)
        let line = Self.expectReadsBack(row, of: emulator.screen)
        Self.expectRepacksEqual(line)
        emulator.feed(ScreenInput.crlf + ScreenInput.crlf)
        #expect(emulator.scrollbackLine(at: 0) == line, "\(shape.name): the scrolled-off line equals the stored row")
    }

    @Test func seededRandomRowsReadBack() {
        var random = SplitMix64(seed: Self.seed)
        var emulator = TerminalEmulator(columns: Self.randomColumns, rows: Self.randomRows)
        for _ in 0 ..< Self.randomLines {
            let pieces = Int(random.next() % UInt64(Self.maxPiecesPerLine))
            for _ in 0 ..< pieces {
                emulator.feed(ScrollbackRandomPieces.piece(&random))
            }
            for index in 0 ..< Self.randomRows {
                Self.expectReadsBack(emulator.screen.row(at: index), of: emulator.screen)
            }
            emulator.feed(ScreenInput.csi("m") + ScreenInput.crlf)
        }
        #expect(emulator.scrollbackCount > 0)
        var scalarWidths = Set<UInt8>()
        var runSizes = Set<Int>()
        var shapes = (perCell: 0, styled: 0, linked: 0)
        for index in 0 ..< emulator.scrollbackCount {
            let line = emulator.scrollbackLine(at: index)
            Self.expectRepacksEqual(line)
            scalarWidths.insert(line.data.scalarWidth)
            runSizes.insert(Int(line.data.runSize))
            shapes.perCell += line.data.cellCount > 0 ? 1 : 0
            shapes.styled += line.data.styleRunCount > 0 ? 1 : 0
            shapes.linked += line.linkRuns.isEmpty ? 0 : 1
        }
        // The seed covers every scalar width and line shape (else the comparisons above would prove less).
        #expect(scalarWidths == [1, 2, 4])
        #expect(runSizes.isSuperset(of: [TerminalCompactStyleRun.size, MemoryLayout<TerminalStyleRun>.stride]))
        #expect(shapes.perCell > 0 && shapes.styled > 0 && shapes.linked > 0)
    }

    /// Stores `row` and checks every column against the row and the screen's tables; returns the stored line.
    @discardableResult
    private static func expectReadsBack(_ row: TerminalRow, of screen: TerminalScreen) -> TerminalScrollbackLine {
        let line = TerminalScrollbackLine(row: row, styles: screen.styles, links: screen.hyperlinks)
        for column in 0 ..< row.columns {
            let cell = row.cells[column]
            #expect(line.characters(at: column) == row.characters(at: column))
            #expect(line.width(at: column) == cell.width)
            #expect(line.style(at: column) == screen.styles.style(for: cell.styleID))
            #expect(line.hyperlink(at: column) == screen.hyperlinks.link(for: cell.linkID))
        }
        #expect(line.isSoftWrapped == row.isSoftWrapped)
        #expect(line.endsWithWrapPadding == (row.isSoftWrapped && row.hasWrapPadding))
        return line
    }

    /// The parts unpacked from `line` (as reflow passes them) make an equal line.
    private static func expectRepacksEqual(_ line: TerminalScrollbackLine) {
        let repacked = TerminalScrollbackLine(
            scalars: line.scalars,
            scalarStarts: line.scalarStarts,
            widths: line.widths,
            styleRuns: line.styleRuns,
            linkRuns: line.linkRuns,
            wrapColumns: line.isSoftWrapped ? Int(line.wrapColumns) : nil,
            endsWithWrapPadding: line.endsWithWrapPadding
        )
        #expect(repacked == line)
    }
}
