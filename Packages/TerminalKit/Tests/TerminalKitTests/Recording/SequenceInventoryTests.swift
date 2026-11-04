import TerminalCore
import Testing

@Suite("Sequence inventory")
struct SequenceInventoryTests {
    private static func lines(_ text: String) -> [String] {
        var parser = VTParser()
        return SequenceInventory.lines(for: parser.feed(Array(text.utf8)))
    }

    @Test func listsEachKindOnceSorted() {
        let stream = "ab\r\n\u{1B}[?1049h\u{1B}[?25;1004l\u{1B}=\u{1B}(B\u{1B}[2J\u{1B}[5;1Hcd\u{1B}[2J\u{07}\u{1C}"
        #expect(Self.lines(stream) == [
            "c0 0x1c", "c0 BEL", "c0 CR", "c0 LF",
            "csi ? h 1049", "csi ? l 1004", "csi ? l 25",
            "csi H", "csi J",
            "esc ( B", "esc =",
            "print",
        ])
    }

    @Test func sgrListsSelectorsWithoutColourArguments() {
        let stream = "\u{1B}[m\u{1B}[1;38;5;196;48;2;1;2;3m\u{1B}[4:3m\u{1B}[58:2::9:9:9m\u{1B}[;31m"
        #expect(Self.lines(stream) == [
            "csi m", "csi m 0", "csi m 1", "csi m 31", "csi m 38;5", "csi m 48;2", "csi m 4:3", "csi m 58:2",
        ])
    }

    @Test func queriesKeepTheirParameters() {
        let stream = "\u{1B}[>c\u{1B}[6n\u{1B}[?2026$p\u{1B}[>4;2m\u{1B}[2 q\u{1B}]11;?\u{07}\u{1B}]0;title\u{07}"
            + "\u{1B}P+q544e\u{1B}\\"
        #expect(Self.lines(stream) == [
            "csi > c", "csi > m 4;2", "csi ? $ p 2026", "csi SP q 2", "csi n 6",
            "dcs + q", "osc 0", "osc 11 ?",
        ])
    }

    @Test func colourSelectorsAreRecognised() {
        for selector in ["30", "37", "38;5", "48:2", "58;2", "90", "107", "41"] {
            #expect(SGRSelectors.isColour(selector), "\(selector)")
        }
        for selector in ["0", "1", "4:3", "39", "49", "7"] {
            #expect(!SGRSelectors.isColour(selector), "\(selector)")
        }
    }
}
