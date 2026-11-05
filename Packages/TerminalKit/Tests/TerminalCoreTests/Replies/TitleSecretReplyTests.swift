@testable import TerminalCore
import Testing

/// TE-SEC-05 complete (brief T7 round B item 5): with a secret title set via OSC 2 and secrets in every other OSC
/// payload, no reply to any query holds the secret or any OSC payload; `CSI 20 t`, `CSI 21 t` and OSC 52 `?` send
/// nothing; DSR 6 still answers (positive control).
struct TitleSecretReplyTests {
    private typealias Probe = ReplyProbe

    /// Every query rounds A and B answer or must refuse.
    static let queries: [[UInt8]] = ReplySecurityTests.queries + [
        Probe.csi("0c"), Probe.csi(">0c"), Probe.csi("0q"), Probe.csi(">0q"),
        OSCInput.bel("10;?"), OSCInput.st("11;?"), OSCInput.bel("12;?"), OSCInput.bel("10;?;?;?"),
        OSCInput.bel("52;c;?"), OSCInput.st("52;;?"), Probe.csi("22t"), Probe.csi("23t"),
    ]

    private static let configuration = TerminalEmulatorConfiguration(
        identity: TerminalIdentity(name: "Kt", version: "1"),
        clipboardWritePolicy: .allow
    )

    @Test(arguments: ["Tr0ub4dor&3-SecretTitle", "mật khẩu bí mật", "S3cr3t\u{9B}0m;?"])
    func noReplyHoldsTheTitleOrAnyOSCPayload(secret: String) {
        var emulator = TerminalEmulator(columns: 20, rows: 6, configuration: Self.configuration)
        emulator.feed(OSCInput.bel("2;" + secret) + OSCInput.st("0;" + secret) + Probe.csi("22;2t"))
        emulator.feed(OSCInput.st("7;file:///" + secret) + OSCInput.st("8;id=sec;https://x/sec"))
        emulator.feed(OSCInput.bel("52;c;U2VjcmV0") + OSCInput.bel("10;sec") + OSCInput.bel("4;1;sec"))
        #expect(!emulator.title.isEmpty)
        var replies: [UInt8] = []
        for query in Self.queries {
            emulator.feed(query)
            replies += emulator.takeReplies()
        }
        #expect(!replies.isEmpty)
        let sanitized = OSCTitleSanitizer.sanitize(secret)
        for needle in [secret, sanitized, "sec", "U2VjcmV0", "Secret", "file:"] {
            #expect(!Probe.contains(replies, Array(needle.utf8)), "reply holds \(needle)")
        }
    }

    @Test(arguments: ["20t", "21t"])
    func titleReportsSendNothingWithATitleSet(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3, configuration: Self.configuration)
        emulator.feed(OSCInput.bel("2;secret") + Probe.csi(body))
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test func clipboardReadSendsNothingEvenWhenWritesAreAllowed() {
        var emulator = TerminalEmulator(columns: 10, rows: 3, configuration: Self.configuration)
        emulator.feed(OSCInput.bel("52;c;U2VjcmV0") + OSCInput.bel("52;c;?") + OSCInput.st("52;;?"))
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test func positiveControlCursorReportAnswersAfterTheSecrets() {
        var emulator = TerminalEmulator(columns: 10, rows: 3, configuration: Self.configuration)
        emulator.feed(OSCInput.bel("2;secret") + Probe.csi("20t") + OSCInput.bel("52;c;?") + Probe.csi("6n"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[1;1R"))
    }
}
