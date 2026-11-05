@testable import TerminalCore
import Testing

/// TE-SEC-05 (round A part): no reply ever contains bytes the program supplied; `CSI 20 t` / `CSI 21 t` send nothing.
struct ReplySecurityTests {
    private typealias Probe = ReplyProbe

    /// Every query round A answers, plus the DCS requests whose data could be echoed.
    static let queries: [[UInt8]] = [
        Probe.csi("c"), Probe.csi(">c"), Probe.csi("=c"), Probe.csi("5n"), Probe.csi("6n"), Probe.csi("?6n"),
        Probe.csi("4$p"), Probe.csi("20$p"), Probe.csi("?1$p"), Probe.csi("?2026$p"), Probe.csi("?99$p"),
        Probe.csi(">q"), Probe.csi("20t"), Probe.csi("21t"), Probe.csi("14t"), Probe.csi("18t"),
        Probe.dcs("$qm"), Probe.dcs("$qr"), Probe.dcs("$q q"), Probe.dcs("$q\"q"), Probe.dcs("+q544e"),
    ]

    /// A secret built from a fixed seed, so a failure replays.
    private static func secret(seed: UInt64) -> (text: String, digits: String) {
        var random = SplitMix64(seed: seed)
        let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let text = String((0 ..< 24).map { _ in letters[Int(random.next() % UInt64(letters.count))] })
        let digits = String(40000 + random.next() % 20000)
        return ("S3cr3t-" + text, digits)
    }

    @Test(arguments: [UInt64(0x5EC0_0005), 0x5EC0_0006, 0x5EC0_0007])
    func noReplyContainsTheSecret(seed: UInt64) {
        let (text, digits) = Self.secret(seed: seed)
        let configuration = TerminalEmulatorConfiguration(identity: TerminalIdentity(name: "Kt", version: "1"))
        var emulator = TerminalEmulator(columns: 20, rows: 6, configuration: configuration)
        emulator.feed(FixtureBytes.osc + FixtureBytes.text("2;" + text) + FixtureBytes.bel)
        emulator.feed(FixtureBytes.osc + FixtureBytes.text("8;id=\(text);https://\(text)/") + FixtureBytes.st)
        emulator.feed(Probe.dcs("$q" + text) + Probe.dcs("+q" + text) + Probe.dcs("z" + text))
        emulator.feed(Probe.csi("\(digits);\(digits)z") + Probe.csi("?\(digits)h") + Probe.csi("\(digits) q"))
        for query in Self.queries {
            emulator.feed(query)
        }
        let replies = emulator.takeReplies()
        #expect(!replies.isEmpty)
        #expect(!Probe.contains(replies, Array(text.utf8)))
        #expect(!Probe.contains(replies, Array(digits.utf8)))
        #expect(!Probe.contains(replies, Array("S3cr3t".utf8)))
    }

    @Test(arguments: ["20t", "21t", "0t", "11t", "13t", "14t", "18t", "19t", "1t", "3;0;0t", "8;1;1t"])
    func windowReportsAndOperationsSendNothing(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(FixtureBytes.osc + FixtureBytes.text("2;secret title") + FixtureBytes.bel)
        emulator.feed(Probe.csi(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func positiveControlCursorReportStillAnswers() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("20t") + Probe.csi("21t") + Probe.csi("6n"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[1;1R"))
    }
}
