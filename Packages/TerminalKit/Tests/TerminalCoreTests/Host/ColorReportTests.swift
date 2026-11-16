@testable import TerminalCore
import Testing

/// OSC 10 / 11 / 12 queries (TE-SEQ-32, brief T7 round B item 1).
struct ColorReportTests {
    private static let colors = TerminalReportColors(
        foreground: TerminalRGB(red: 0xD0, green: 0x0A, blue: 0x00),
        background: TerminalRGB(red: 0x12, green: 0x34, blue: 0xFF),
        cursor: TerminalRGB(red: 0x01, green: 0x80, blue: 0x7F)
    )
    private static let configuration = TerminalEmulatorConfiguration(reportColors: colors)

    private static func replies(_ input: [UInt8]) -> [UInt8] {
        ReplyProbe.replies(to: input, configuration: configuration)
    }

    @Test(arguments: [
        ("10;?", "^[]10;rgb:d0d0/0a0a/0000"),
        ("11;?", "^[]11;rgb:1212/3434/ffff"),
        ("12;?", "^[]12;rgb:0101/8080/7f7f"),
    ])
    func eachQueryIsAnsweredWithTheQuerysTerminator(query: String, reply: String) {
        #expect(Self.replies(OSCInput.bel(query)) == ReplyProbe.bytes(reply) + FixtureBytes.bel)
        #expect(Self.replies(OSCInput.st(query)) == ReplyProbe.bytes(reply + "^[\\"))
    }

    @Test func multiQueryAnswersEachFollowingColour() {
        let replies = Self.replies(OSCInput.bel("10;?;?;?;?"))
        let expected = ["^[]10;rgb:d0d0/0a0a/0000", "^[]11;rgb:1212/3434/ffff", "^[]12;rgb:0101/8080/7f7f"]
            .flatMap { ReplyProbe.bytes($0) + FixtureBytes.bel }
        #expect(replies == expected)
    }

    @Test func setsAreIgnoredAndQueriesAmongThemAnswered() {
        var emulator = OSCInput.emulator(
            OSCInput.bel("10;#ffffff") + OSCInput.bel("11;rgb:0/0/0") + OSCInput.bel("12") + OSCInput.bel("10;red;?"),
            configuration: Self.configuration
        )
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[]11;rgb:1212/3434/ffff") + FixtureBytes.bel)
        #expect(emulator.ignoredSequenceCount == 3)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func defaultsAnswerUntilTheThemeChanges() {
        var emulator = OSCInput.emulator(OSCInput.bel("11;?"))
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[]11;rgb:ffff/ffff/ffff") + FixtureBytes.bel)
        emulator.configuration = Self.configuration
        emulator.feed(OSCInput.bel("11;?"))
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[]11;rgb:1212/3434/ffff") + FixtureBytes.bel)
    }

    @Test func queryIsAnsweredWhateverTheSplit() {
        let input = OSCInput.st("10;?;?")
        let whole = Self.replies(input)
        #expect(!whole.isEmpty)
        for offset in 0 ... input.count {
            #expect(ReplyProbe.replies(to: input, splitAt: offset, configuration: Self.configuration) == whole)
        }
        #expect(ReplyProbe.repliesByteAtATime(to: input, configuration: Self.configuration) == whole)
    }

    @Test(arguments: ["104", "104;1", "110", "111", "112"])
    func resetsAreHandledWithoutEffect(body: String) {
        var emulator = OSCInput.emulator(OSCInput.bel(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    /// OSC 133 left this list by design in step 49 (shell integration marks rows; `ShellRowMarkTests`).
    @Test(arguments: ["4;1;?", "4;1;#ff0000", "5;0;?", "13;?", "17;?", "19;?", "105", "117", "1337;x"])
    func otherColourAndKnownOSCsAreIgnoredWithoutReply(body: String) {
        var emulator = OSCInput.emulator(OSCInput.bel(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    /// OSC 9 and 777 left this list by design in step 50 (agent signals, queued for the host;
    /// `AgentPayloadQueueTests`);
    /// 99 and 778 keep the "unknown number" case.
    @Test(arguments: ["99;notify", "778;x", "x;1", ";2", "123456;a", ""])
    func unknownOrMalformedOSCsAreUnhandled(body: String) {
        var emulator = OSCInput.emulator(OSCInput.bel(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.unhandledSequenceCount == 1)
    }
}
