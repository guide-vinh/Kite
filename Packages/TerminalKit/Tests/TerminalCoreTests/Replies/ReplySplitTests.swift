@testable import TerminalCore
import Testing

/// Every query gives the same replies fed whole, split at every offset, and one byte at a time (TE-PAR-02).
struct ReplySplitTests {
    private typealias Probe = ReplyProbe

    /// Each query with its exact expected reply, after `CSI 2;3 H` and `CSI 1;31 m` set some state.
    static let cases: [(query: [UInt8], reply: String)] = [
        (Probe.csi("c"), "^[[?62;22c"),
        (Probe.csi(">c"), "^[[>1;277;0c"),
        (Probe.csi("5n"), "^[[0n"),
        (Probe.csi("6n"), "^[[2;3R"),
        (Probe.csi("?6n"), "^[[?2;3R"),
        (Probe.csi("?2004$p"), "^[[?2004;2$y"),
        (Probe.csi("?7$p"), "^[[?7;1$y"),
        (Probe.csi("4$p"), "^[[4;2$y"),
        (Probe.csi(">q"), "^[P>|Kt 7^[\\"),
        (Probe.dcs("$qm"), "^[P1$r0;1;31m^[\\"),
        (Probe.dcs("$qr"), "^[P1$r1;6r^[\\"),
        (Probe.dcs("$q q"), "^[P1$r1 q^[\\"),
        (Probe.dcs("$qx"), "^[P0$r^[\\"),
        (Probe.dcs("+q544e"), "^[P0+r^[\\"),
    ]

    static let configuration = TerminalEmulatorConfiguration(identity: TerminalIdentity(name: "Kt", version: "7"))

    @Test(arguments: 0 ..< cases.count)
    func replyIsTheSameForEverySplit(index: Int) {
        let (query, reply) = Self.cases[index]
        let input = Probe.csi("2;3H") + Probe.csi("1;31m") + query
        let expected = Probe.bytes(reply)
        #expect(Probe.replies(to: input, configuration: Self.configuration) == expected)
        #expect(Probe.repliesByteAtATime(to: input, configuration: Self.configuration) == expected)
        for offset in 0 ... input.count {
            let split = Probe.replies(to: input, splitAt: offset, configuration: Self.configuration)
            #expect(split == expected, "split at \(offset)")
        }
    }

    @Test func allQueriesTogetherAnswerInOrder() {
        let input = Probe.csi("2;3H") + Probe.csi("1;31m") + Self.cases.flatMap(\.query)
        let expected = Self.cases.flatMap { Probe.bytes($0.reply) }
        #expect(Probe.replies(to: input, configuration: Self.configuration) == expected)
        #expect(Probe.repliesByteAtATime(to: input, configuration: Self.configuration) == expected)
    }

    @Test func takeRepliesEmptiesTheBuffer() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("5n"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[0n"))
        #expect(emulator.takeReplies().isEmpty)
    }
}
