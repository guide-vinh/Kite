@testable import TerminalCore
import Testing

/// The link table cap, compaction and drop, and links kept in scrollback (TE-SEC-06, brief T7 round B item 1).
struct HyperlinkTableTests {
    private static func open(_ uri: String, id: String? = nil) -> [UInt8] {
        OSCInput.st("8;" + (id.map { "id=" + $0 } ?? "") + ";" + uri)
    }

    private static func emulator(columns: Int = 4, rows: Int = 2, maxHyperlinks: Int) -> TerminalEmulator {
        TerminalEmulator(
            columns: columns,
            rows: rows,
            scrollbackLineCap: 100,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes,
            maxStyles: TerminalLimits.maxStyles,
            maxHyperlinks: maxHyperlinks
        )
    }

    @Test func fullTableCompactsToTheIDsCellsUse() {
        var emulator = Self.emulator(maxHyperlinks: 2)
        emulator.feed(Self.open("https://a/") + ScreenInput.text("a") + Self.open("https://b/") + ScreenInput.csi("2J"))
        emulator.feed(ScreenInput.csi("H"))
        // Link b was opened but printed nothing; the screen is erased, so no cell uses a or b.
        emulator.feed(Self.open("https://c/") + ScreenInput.text("c"))
        let id = emulator.screen.row(at: 0).cells[0].linkID
        #expect(emulator.hyperlink(for: id)?.uri == "https://c/")
        #expect(emulator.screen.hyperlinks.compactionCount == 1)
        #expect(emulator.screen.hyperlinks.count == 1)
        #expect(id == 1, "freed ids are reused, lowest first")
        #expect(emulator.screen.droppedHyperlinkCount == 0)
    }

    @Test func compactionKeepsLinksOfTheScreenNotShown() {
        var emulator = Self.emulator(maxHyperlinks: 2)
        emulator.feed(Self.open("https://normal/") + ScreenInput.text("n") + ScreenInput.csi("?1049h"))
        emulator.feed(Self.open("https://alt/") + ScreenInput.text("a") + ScreenInput.csi("2J"))
        emulator.feed(Self.open("https://new/") + ScreenInput.text("b"))
        emulator.feed(ScreenInput.csi("?1049l"))
        let normalID = emulator.screen.row(at: 0).cells[0].linkID
        #expect(emulator.hyperlink(for: normalID)?.uri == "https://normal/")
    }

    @Test func linkThatStillDoesNotFitIsDroppedAndCounted() {
        var emulator = Self.emulator(maxHyperlinks: 2)
        emulator.feed(Self.open("https://a/") + ScreenInput.text("a") + Self.open("https://b/") + ScreenInput.text("b"))
        emulator.feed(Self.open("https://c/") + ScreenInput.text("c"))
        let cells = emulator.screen.row(at: 0).cells
        #expect(cells[2].linkID == TerminalCell.noLinkID)
        #expect(emulator.screen.droppedHyperlinkCount == 1)
        #expect(emulator.screen.hyperlinks.count == 2)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func compactionIsAmortisedByCellWrites() {
        var emulator = Self.emulator(maxHyperlinks: 1)
        emulator.feed(Self.open("https://a/") + ScreenInput.text("a"))
        emulator.feed(Self.open("https://b/") + Self.open("https://c/"))
        // The first compaction ran at once (a is still used); the second waits for 2 × 4 × 2 cell writes.
        #expect(emulator.screen.hyperlinks.compactionCount == 1)
        #expect(emulator.screen.droppedHyperlinkCount == 2)
        emulator.feed(ScreenInput.csi("2J") + ScreenInput.csi("2J"))
        emulator.feed(Self.open("https://d/") + ScreenInput.text("d"))
        #expect(emulator.screen.hyperlinks.compactionCount == 2)
        #expect(emulator.hyperlink(for: 1)?.uri == "https://d/")
    }

    @Test func sharedLinkStillFitsWhenTheTableIsFull() {
        var emulator = Self.emulator(maxHyperlinks: 1)
        emulator.feed(Self.open("https://a/", id: "x") + ScreenInput.text("a") + Self.open("https://a/", id: "x"))
        emulator.feed(ScreenInput.text("b"))
        let cells = emulator.screen.row(at: 0).cells
        #expect(cells[0].linkID == cells[1].linkID)
        #expect(emulator.screen.droppedHyperlinkCount == 0)
    }

    @Test func scrollbackKeepsResolvedLinkRuns() {
        var emulator = Self.emulator(columns: 6, rows: 1, maxHyperlinks: 2)
        emulator.feed(ScreenInput.text("x") + Self.open("https://a/", id: "q") + ScreenInput.text("ab"))
        emulator.feed(OSCInput.st("8;;") + ScreenInput.text(" ") + Self.open("https://b/") + ScreenInput.text(" "))
        emulator.feed(OSCInput.st("8;;") + ScreenInput.crlf)
        #expect(emulator.scrollbackCount == 1)
        let line = emulator.scrollbackLine(at: 0)
        #expect(line.columns == 5, "a linked space at the end is not trimmed")
        let links = (0 ..< 6).map { line.hyperlink(at: $0) }
        let linkA = TerminalHyperlink(uri: "https://a/", id: "q")
        let linkB = TerminalHyperlink(uri: "https://b/", id: nil)
        #expect(links == [nil, linkA, linkA, nil, linkB, nil])
        ScreenGolden.check(
            TerminalScreenSnapshot.text(of: emulator.screen, includeScrollback: true),
            name: "links-scrollback-runs"
        )
    }

    @Test func linkRunsCountInTheByteEstimate() {
        var plain = Self.emulator(columns: 6, rows: 1, maxHyperlinks: 4)
        plain.feed(ScreenInput.text("abc") + ScreenInput.crlf)
        var linked = Self.emulator(columns: 6, rows: 1, maxHyperlinks: 4)
        linked.feed(Self.open("https://example.invalid/", id: "id1") + ScreenInput.text("abc") + ScreenInput.crlf)
        let extra = linked.scrollbackLine(at: 0).byteEstimate - plain.scrollbackLine(at: 0).byteEstimate
        #expect(extra >= "https://example.invalid/".utf8.count + "id1".utf8.count)
        #expect(linked.screen.scrollback.byteCount == linked.scrollbackLine(at: 0).byteEstimate)
    }
}
