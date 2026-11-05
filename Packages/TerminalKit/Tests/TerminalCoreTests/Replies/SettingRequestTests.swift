@testable import TerminalCore
import Testing

/// DECRQSS (`DCS $ q … ST`), XTGETTCAP (`DCS + q … ST`) and other DCS strings (TE-SEQ-35, -36).
struct SettingRequestTests {
    private typealias Probe = ReplyProbe

    /// SGR sequences, each covering an attribute, a colour form, an underline style or the underline colour.
    static let styles = [
        "1", "2", "3", "4", "5", "6", "7", "8", "9", "53", "21", "4:3", "4:4", "4:5",
        "31", "47", "92", "104", "38;5;200", "48;5;16", "38;2;1;2;3", "48:2::250:128:0", "58;5;9", "58:2::7:8:9",
        "1;3;4:3;38;2;10;20;30;48;5;99;58;2;1;1;1;9;53;7",
    ]

    /// Feeding `CSI <report> m` after `CSI 0 m` gives the same style back.
    @Test(arguments: styles)
    func sgrReportRoundTrips(sgr: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(sgr + "m"))
        let style = emulator.screen.currentStyle
        #expect(style != .default)
        emulator.feed(Probe.dcs("$qm"))
        let reply = emulator.takeReplies()
        let prefix = Probe.bytes("^[P1$r")
        let suffix = Probe.bytes("m^[\\")
        #expect(reply.starts(with: prefix))
        #expect(reply.suffix(suffix.count).elementsEqual(suffix))
        let report = String(decoding: reply.dropFirst(prefix.count).dropLast(suffix.count), as: UTF8.self)
        #expect(report.hasPrefix("0"))
        var replay = TerminalEmulator(columns: 10, rows: 3)
        replay.feed(Probe.csi("1;4:3;32m") + Probe.csi("0m") + Probe.csi(report + "m"))
        #expect(replay.screen.currentStyle == style, "report \(report)")
    }

    @Test func defaultStyleReportsZero() {
        #expect(Probe.replies(to: Probe.dcs("$qm")) == Probe.bytes("^[P1$r0m^[\\"))
    }

    @Test func marginsReportTheRegion() {
        #expect(Probe.replies(to: Probe.csi("2;5r") + Probe.dcs("$qr")) == Probe.bytes("^[P1$r2;5r^[\\"))
    }

    @Test func cursorStyleReportsTheDECSCUSRNumber() {
        for number in 1 ... 6 {
            let replies = Probe.replies(to: Probe.csi("\(number) q") + Probe.dcs("$q q"))
            #expect(replies == Probe.bytes("^[P1$r\(number) q^[\\"))
        }
        #expect(Probe.replies(to: Probe.dcs("$q q")) == Probe.bytes("^[P1$r1 q^[\\"))
    }

    @Test(arguments: ["$q", "$qx", "$q\"p", "$qmm", "$qSECRET", "$q q ", "$qs"])
    func unknownSettingIsInvalidWithoutEcho(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.dcs(body))
        #expect(emulator.takeReplies() == Probe.bytes("^[P0$r^[\\"))
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test(arguments: ["+q", "+q544e", "+q536d756c78", "+qSECRET;696e646e"])
    func termcapRequestIsNeverAnsweredWithData(body: String) {
        #expect(Probe.replies(to: Probe.dcs(body)) == Probe.bytes("^[P0+r^[\\"))
    }

    /// Sixel, tmux passthrough, vim's `DCS z z ST` probe, a marked or parameterised request: no reply, no state.
    @Test(arguments: ["zz", "q#0;2;0;0;0", "1;2q", "tmux;x", "?$qm", ">|x", "1$r0m", "$pm"])
    func otherStringsAreIgnored(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(ScreenInput.text("ab"))
        let before = TerminalScreenSnapshot.text(of: emulator.screen)
        emulator.feed(Probe.dcs(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(TerminalScreenSnapshot.text(of: emulator.screen) == before)
    }
}
