import TerminalCore
import Testing

/// Sequence extraction (brief T16 B3) on synthetic streams from the public specs (xterm ctlseqs, the kitty keyboard
/// protocol document).
@Suite("Sequence extraction")
struct SequenceExtractionTests {
    private static func recording(output: String, input: String = "") -> TermRecording {
        var events: [TermRecordingEvent] = [.output(milliseconds: 0, bytes: Array(output.utf8))]
        if !input.isEmpty {
            events.append(.input(milliseconds: 1, bytes: Array(input.utf8)))
        }
        return TermRecording(
            program: "kite-session", version: "test", size: TermRecordingSize(rows: 24, columns: 80),
            recordedDate: "2026-11-06", events: events, formatVersion: TermRecording.version2
        )
    }

    @Test func inventoryCountsEachKind() {
        var parser = VTParser()
        let actions = parser.feed(Array("a\r\nb\r\n\u{1B}[1;31mc\u{1B}[m\u{1B}[?25l\u{1B}[?25h".utf8))
        let counts = Dictionary(uniqueKeysWithValues: SequenceInventory.counts(for: actions)
            .map { ($0.kind, $0.count) })
        #expect(counts == ["print": 3, "c0 CR": 2, "c0 LF": 2, "csi m 1": 1, "csi m 31": 1, "csi m": 1,
                           "csi ? l 25": 1, "csi ? h 25": 1])
    }

    @Test func kittyKeyboardPushPopSetAndQuery() {
        let report = SequenceExtractionReport(Self
            .recording(output: "\u{1B}[>1u\u{1B}[>3u\u{1B}[<2u\u{1B}[=5;2u\u{1B}[?u"))
        #expect(report.output["csi > u 1"] == 1 && report.output["csi > u 3"] == 1)
        #expect(report.output["csi < u 2"] == 1 && report.output["csi = u 5;2"] == 1 && report.output["csi ? u"] == 1)
        let paragraph = report.decisionParagraph
        #expect(paragraph.hasPrefix("Claude Code pushed kitty keyboard flags: yes (flags 1 ×1, 3 ×1); popped: 1; "
                + "set (CSI = u): 5;2 ×1; queried (CSI ? u): 1; modifyOtherKeys (CSI > 4 m): not set;"))
    }

    @Test func noKittyAndModifyOtherKeys() {
        let paragraph = SequenceExtractionReport(Self.recording(output: "\u{1B}[>4;2m\u{1B}[?1h\u{1B}="))
            .decisionParagraph
        #expect(paragraph
            .contains("pushed kitty keyboard flags: no; popped: 0; set (CSI = u): none; queried (CSI ? u): 0"))
        #expect(paragraph.contains("modifyOtherKeys (CSI > 4 m): 4;2 ×1; DECCKM set: 1;"))
    }

    @Test func decModesPasteFocusSyncAndMouseHaveTheirSections() {
        let output = "\u{1B}[?2004h\u{1B}[?1004h\u{1B}[?2026h\u{1B}[?2026l\u{1B}[?1000;1006h\u{1B}[?1049h\u{1B}[?2004l"
        let report = SequenceExtractionReport(Self.recording(output: output))
        #expect(report.decisionParagraph.contains("bracketed paste: set 1, reset 1; focus reporting: set 1, reset 0; "
                + "synchronized output: set 1, reset 1;"))
        let section = report.text.components(separatedBy: "Bracketed paste, focus, synchronized output, mouse\n")[1]
            .components(separatedBy: "DEC private modes")[0]
        #expect(section == "  csi ? h 1000 ×1\n  csi ? h 1004 ×1\n  csi ? h 1006 ×1\n  csi ? h 2004 ×1\n"
            + "  csi ? h 2026 ×1\n  csi ? l 2004 ×1\n  csi ? l 2026 ×1\n")
        #expect(report.text.contains("  csi ? h 1049 ×1\n"))
    }

    @Test func oscDcsProbesAndQueriesAreListed() {
        let output = "\u{1B}]0;t\u{07}\u{1B}]11;?\u{1B}\\\u{1B}P$qm\u{1B}\\\u{1B}[?2026$p\u{1B}[c\u{1B}[>c\u{1B}[>q"
        let text = SequenceExtractionReport(Self.recording(output: output)).text
        for line in ["  osc 0 ×1", "  osc 11 ? ×1", "  dcs $ q ×1", "  csi ? $ p 2026 ×1", "  csi c ×1", "  csi > c ×1",
                     "  csi > q ×1"]
        {
            #expect(text.contains(line + "\n"), "\(line)")
        }
    }

    @Test func inputKeyEncodingsWithoutText() {
        let input = "hello\r\u{1B}\r\u{1B}[13;2u\u{1B}[27;2;13~\n\u{1B}[A\u{1B}OP\u{7F}\u{1B}b\u{1B}[<0;12;5M\u{1B}[I"
            + "\u{1B}[200~secret text\r\u{1B}[201~\u{03}"
        let inventory = InputKeyInventory(Array(input.utf8))
        #expect(inventory.counts == [
            "c0 CR": 1, "esc CR": 1, "csi 13;2 u": 1, "csi 27;2;13 ~": 1, "c0 LF": 1, "csi A": 1, "ss3 P": 1,
            "c0 DEL": 1, "esc print": 1, "csi < M": 1, "csi I": 1, "paste": 1, "c0 0x03": 1,
        ])
        #expect(inventory.printBytes == 5 && inventory.pastedBytes == 12)
    }

    @Test func incompleteInputSequencesAreCountedNotSwallowed() {
        let inventory = InputKeyInventory(Array("\u{1B}[1\r\u{1B}[".utf8))
        #expect(inventory.counts == ["csi (incomplete)": 1, "c0 CR": 1, "esc print": 1])
    }

    @Test func enterLikeInputInTheParagraph() {
        let report = SequenceExtractionReport(SyntheticLiveRecording.make())
        #expect(report.decisionParagraph.hasSuffix("Enter-like input: CR 2, LF 0, ESC CR 1, CSI 13;2 u 1, "
                + "CSI 27;2;13 ~ 1; other kitty-encoded keys (CSI … u): 0."))
        #expect(report.decisionParagraph.contains("pushed kitty keyboard flags: yes (flags 1 ×1); popped: 1;"))
    }

    @Test func reportHasNoPrintedOrTypedText() {
        let report = SequenceExtractionReport(SyntheticLiveRecording.make())
        for text in ["Welcome", "bye", "claude", "there", FakeSecrets.secretKey, FakeSecrets.mailAddress] {
            #expect(!report.text.contains(text), "\(text)")
        }
    }
}
