@testable import TerminalCore
import Testing

/// OSC 8 hyperlinks on the screen (TE-SEQ-31, brief T7 round B item 1).
struct HyperlinkTests {
    private static func open(_ uri: String, id: String? = nil) -> [UInt8] {
        OSCInput.st("8;" + (id.map { "id=" + $0 } ?? "") + ";" + uri)
    }

    private static let close = OSCInput.st("8;;")

    private static func linkIDs(_ emulator: TerminalEmulator, row: Int = 0) -> [UInt16] {
        emulator.screen.row(at: row).cells.map(\.linkID)
    }

    @Test func printedCellsGetTheLinkUntilItEnds() {
        let emulator = OSCInput.emulator(
            Self.open("https://a.example/") + ScreenInput.text("ab") + Self.close + ScreenInput.text("c"),
            columns: 4,
            rows: 1
        )
        let id = Self.linkIDs(emulator)[0]
        #expect(id != TerminalCell.noLinkID)
        #expect(Self.linkIDs(emulator) == [id, id, 0, 0])
        #expect(emulator.hyperlink(for: id) == TerminalHyperlink(uri: "https://a.example/", id: nil))
        #expect(emulator.hyperlink(for: 0) == nil)
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func wideCharacterHeadAndTailBothGetTheLink() {
        let emulator = OSCInput.emulator(Self.open("https://x/") + ScreenInput.text("中"), columns: 3, rows: 1)
        let ids = Self.linkIDs(emulator)
        #expect(ids[0] != 0 && ids[0] == ids[1] && ids[2] == 0)
    }

    @Test func sameIDAndURIShareOneLinkID() {
        let emulator = OSCInput.emulator(
            Self.open("https://x/", id: "a") + ScreenInput.text("1") + Self.close + ScreenInput.text("-") +
                Self.open("https://x/", id: "a") + ScreenInput.text("2") +
                Self.open("https://y/", id: "a") + ScreenInput.text("3") +
                Self.open("https://x/", id: "b") + ScreenInput.text("4"),
            columns: 5,
            rows: 1
        )
        let ids = Self.linkIDs(emulator)
        #expect(ids[0] == ids[2])
        #expect(ids[1] == 0)
        #expect(Set([ids[0], ids[3], ids[4]]).count == 3)
        #expect(emulator.hyperlink(for: ids[4]) == TerminalHyperlink(uri: "https://x/", id: "b"))
    }

    @Test func linksWithoutIDGetANewIDEachOpen() {
        let emulator = OSCInput.emulator(
            Self.open("https://x/") + ScreenInput.text("1") + Self.open("https://x/") + ScreenInput.text("2") +
                Self.open("https://x/", id: "") + ScreenInput.text("3"),
            columns: 3,
            rows: 1
        )
        let ids = Self.linkIDs(emulator)
        #expect(Set(ids).count == 3)
        #expect(emulator.hyperlink(for: ids[2])?.id == nil)
    }

    @Test func otherParametersAreSkippedAndIDIsFound() {
        let emulator = OSCInput.emulator(Self.open("https://x/", id: "k:foo=bar") + ScreenInput.text("1"))
        let link = emulator.hyperlink(for: Self.linkIDs(emulator)[0])
        #expect(link == TerminalHyperlink(uri: "https://x/", id: "k"))
    }

    @Test(arguments: [
        "8;;https://x/a b", // space
        "8;;https://x/\u{E9}", // non-ASCII byte
        "8;id=a b;https://x/", // id with a space
        "8;https://x/", // no params separator
        "8",
    ])
    func badLinksAreIgnoredAndEndTheOpenLink(body: String) {
        let emulator = OSCInput.emulator(
            Self.open("https://ok/") + ScreenInput.text("a") + OSCInput.st(body) + ScreenInput.text("b"),
            columns: 2,
            rows: 1
        )
        #expect(Self.linkIDs(emulator)[0] != 0)
        #expect(Self.linkIDs(emulator)[1] == 0)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func uriAndIDLimits() {
        let uriAtLimit = "https://x/" + String(repeating: "a", count: TerminalLimits.maxHyperlinkURIBytes - 10)
        let idAtLimit = String(repeating: "i", count: TerminalLimits.maxHyperlinkIDBytes)
        var emulator = OSCInput.emulator(Self.open(uriAtLimit, id: idAtLimit) + ScreenInput.text("a"))
        #expect(emulator.hyperlink(for: Self.linkIDs(emulator)[0]) == TerminalHyperlink(uri: uriAtLimit, id: idAtLimit))
        emulator.feed(ScreenInput.cr + Self.open(uriAtLimit + "a") + ScreenInput.text("b"))
        emulator.feed(ScreenInput.cr + Self.open("https://x/", id: idAtLimit + "i") + ScreenInput.text("c"))
        #expect(Self.linkIDs(emulator)[0] == 0)
        #expect(emulator.ignoredSequenceCount == 2)
    }

    @Test func eraseAndScrollInGiveNoLink() {
        var emulator = OSCInput.emulator(Self.open("https://x/") + ScreenInput.text("abcd"), columns: 4, rows: 2)
        emulator.feed(ScreenInput.csi("1;2H") + ScreenInput.csi("X") + ScreenInput.csi("1;4H") + ScreenInput.csi("@"))
        let ids = Self.linkIDs(emulator)
        #expect(ids[1] == 0 && ids[3] == 0 && ids[0] != 0 && ids[2] != 0)
        emulator.feed(ScreenInput.csi("2;1H") + ScreenInput.lf + ScreenInput.lf)
        #expect(Self.linkIDs(emulator, row: 1).allSatisfy { $0 == 0 })
    }

    @Test func risEndsTheLinkAndEmptiesTheTable() {
        let emulator = OSCInput
            .emulator(Self.open("https://x/") + ScreenInput.text("a") + ScreenInput.esc("c") + ScreenInput.text("b"))
        #expect(Self.linkIDs(emulator).allSatisfy { $0 == 0 })
        #expect(emulator.screen.hyperlinks.count == 0)
    }

    @Test func snapshotShowsLinkRunsAndTheTable() {
        let emulator = OSCInput.emulator(
            ScreenInput.text("x") + Self.open("https://a/", id: "n") + ScreenInput.text("ab") + Self.close +
                ScreenInput.text("y") + Self.open("https://b/") + ScreenInput.text("中"),
            columns: 8,
            rows: 2
        )
        ScreenGolden.check(TerminalScreenSnapshot.text(of: emulator.screen), name: "links-runs-and-table")
    }

    @Test func linkIDsAndTheTableMatchWhateverTheSplit() {
        let input = Self.open("https://a/", id: "n") + ScreenInput.text("ab") + Self.close + Self.open("https://b/")
            + ScreenInput.text("c")
        let whole = OSCInput.emulator(input)
        for offset in 0 ... input.count {
            var split = TerminalEmulator(columns: 20, rows: 4)
            split.feed(input[..<offset])
            split.feed(input[offset...])
            #expect(TerminalScreenSnapshot.text(of: split.screen) == TerminalScreenSnapshot.text(of: whole.screen))
        }
    }
}
