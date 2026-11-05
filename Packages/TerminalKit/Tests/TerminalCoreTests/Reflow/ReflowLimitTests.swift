@testable import TerminalCore
import Testing

/// Reflow against the caps (brief T13 items 5 and 9): the scrollback line and byte caps, and full style and link
/// tables while rows are pulled back from the scrollback.
struct ReflowLimitTests {
    private typealias Input = ScreenInput
    private static let largeByteCap = 1 << 20

    private static func emulator(
        columns: Int,
        rows: Int,
        lineCap: Int,
        byteCap: Int = largeByteCap,
        maxStyles: Int = TerminalLimits.maxStyles,
        maxHyperlinks: Int = TerminalLimits.maxHyperlinks
    ) -> TerminalEmulator {
        TerminalEmulator(
            columns: columns,
            rows: rows,
            scrollbackLineCap: lineCap,
            maxScrollbackBytes: byteCap,
            maxStyles: maxStyles,
            maxHyperlinks: maxHyperlinks
        )
    }

    @Test func lineCapKeepsTheNewestLinesDuringReflow() {
        var emulator = Self.emulator(columns: 10, rows: 2, lineCap: 3)
        let lines = ["aaaaaaaaaa", "bbbbbbbbbb", "cccccccccc", "dddddddddd", "e"]
        emulator.feed(Array(lines.map(Input.text).joined(separator: Input.crlf)))
        #expect(emulator.scrollbackCount == 3)
        _ = emulator.takeChanges()
        emulator.resize(columns: 5, rows: 2)
        // At 5 columns the grid shows the second half of `d…` and `e`; the first half of `d…` and both halves of
        // `c…` are the 3 newest rows above it and stay; `a…` and `b…` are dropped, oldest first.
        #expect(emulator.scrollbackCount == 3)
        ReflowCheck.golden(emulator, "reflow-scrollback-line-cap")
        let changes = emulator.takeChanges()
        #expect(changes.scrollbackCleared && changes.scrollbackLinesAdded == 3 && changes.needsFullRedraw)
    }

    @Test func byteCapKeepsTheNewestLinesThatFit() {
        var reference = Self.emulator(columns: 10, rows: 1, lineCap: 100)
        reference.feed(Input.text("ab") + Input.crlf)
        let lineBytes = reference.scrollbackLine(at: 0).byteEstimate
        var emulator = Self.emulator(columns: 4, rows: 1, lineCap: 100, byteCap: 2 * lineBytes)
        emulator.feed(Input.text("abcdefgh"))
        // At 2 columns: `ab`, `cd`, `ef` above `gh`; two lines of `lineBytes` fit, so `ab` is dropped.
        emulator.resize(columns: 2, rows: 1)
        #expect(emulator.scrollbackCount == 2)
        #expect(emulator.scrollbackLine(at: 0).characters(at: 0) == ["c"])
        #expect(emulator.scrollbackLine(at: 1).characters(at: 0) == ["e"])
        #expect(emulator.screen.scrollback.byteCount <= 2 * lineBytes)
    }

    @Test func fullStyleTableFallsBackToTheDefaultStyleOnPullBack() {
        // A table of 3 styles (default, red, green). Red leaves the grid with `AAAA`; yellow then compacts red away.
        var emulator = Self.emulator(columns: 4, rows: 2, lineCap: 10, maxStyles: 3)
        emulator.feed(Input.csi("31m") + Input.text("AAAA") + Input.crlf + Input.csi("32m") + Input.text("BBBBBBBB"))
        emulator.feed(Input.csi("33m"))
        #expect(emulator.scrollbackCount == 1)
        #expect(emulator.screen.styleCompactionCount == 1)
        // Widening joins `BBBBBBBB` into one row, so `AAAA` is pulled back; red no longer fits the full table and no
        // compaction is due (no cell written since the last one): the default style, counted.
        emulator.resize(columns: 8, rows: 2)
        #expect(emulator.scrollbackCount == 0)
        #expect(emulator.screen.characters(atRow: 0, column: 0) == ["A"])
        #expect(emulator.screen.style(atRow: 0, column: 0) == .default)
        #expect(emulator.screen.style(atRow: 1, column: 0).foreground == .indexed(2))
        #expect(emulator.screen.droppedStyleCount == 1)
    }

    /// Storing a pulled-back link can compact the link table while an OSC 8 link is open and has no cell yet; the
    /// open link must survive (found by the grammar fuzz at 20 000 inputs).
    @Test func pullBackCompactionKeepsTheOpenLink() {
        var emulator = Self.emulator(columns: 4, rows: 2, lineCap: 10, maxHyperlinks: 2)
        emulator.feed(OSCInput.st("8;;https://example.test/one") + Input.text("AAAA") + OSCInput.st("8;;"))
        emulator.feed(Input.crlf + Input.text("BBBBBBBB") + OSCInput.st("8;;https://example.test/three"))
        emulator.resize(columns: 8, rows: 2)
        #expect(emulator.screen.hyperlink(for: emulator.screen.row(at: 0).cells[0].linkID)?
            .uri == "https://example.test/one")
        emulator.feed(Input.text("C"))
        let cursor = emulator.screen.cursor
        let linkID = emulator.screen.row(at: cursor.row).cells[cursor.column - 1].linkID
        #expect(emulator.screen.hyperlink(for: linkID)?.uri == "https://example.test/three")
    }

    @Test func fullLinkTableDropsThePulledBackLink() {
        // A table of one link. `one` leaves the grid with `AAAA`, so storing `two` compacts `one` away.
        var emulator = Self.emulator(columns: 4, rows: 2, lineCap: 10, maxHyperlinks: 1)
        emulator.feed(OSCInput.st("8;;https://example.test/one") + Input.text("AAAA") + OSCInput.st("8;;"))
        emulator.feed(Input.crlf + Input.text("BBBBBBBB"))
        emulator.feed(OSCInput.st("8;;https://example.test/two") + Input.text("C") + OSCInput.st("8;;"))
        #expect(emulator.scrollbackLine(at: 0).hyperlink(at: 0)?.uri == "https://example.test/one")
        // Three rows at 8 columns: `BBBBBBBB` and `C` take two, `AAAA` is pulled back; `one` no longer fits the
        // full table and no compaction is due: no link, counted.
        emulator.resize(columns: 8, rows: 3)
        #expect(emulator.scrollbackCount == 0)
        #expect(emulator.screen.characters(atRow: 0, column: 0) == ["A"])
        #expect(emulator.screen.row(at: 0).cells[0].linkID == TerminalCell.noLinkID)
        let twoID = emulator.screen.row(at: 2).cells[0].linkID
        #expect(emulator.screen.hyperlink(for: twoID)?.uri == "https://example.test/two")
        #expect(emulator.screen.droppedHyperlinkCount == 1)
    }
}
