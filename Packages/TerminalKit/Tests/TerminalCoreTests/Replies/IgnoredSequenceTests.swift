@testable import TerminalCore
import Testing

/// Sequences recognised and deliberately left without effect count in `ignoredSequenceCount`, not in
/// `unhandledSequenceCount` (brief T7 design choice): no reply, no change to the screen.
struct IgnoredSequenceTests {
    private typealias Probe = ReplyProbe

    static let ignored: [(name: String, bytes: [UInt8])] = [
        ("DA3", Probe.csi("=c")),
        ("DSR 15", Probe.csi("15n")),
        ("XTWINOPS 20", Probe.csi("20t")),
        ("XTWINOPS 8", Probe.csi("8;10;40t")),
        ("XTMODKEYS", Probe.csi(">4;2m")),
        ("XTMODKEYS empty value", Probe.csi(">4;m")),
        ("XTQMODKEYS", Probe.csi("?4m")),
        ("kitty query", Probe.csi("?u")),
        ("kitty push", Probe.csi(">1u")),
        ("kitty pop", Probe.csi("<u")),
        ("kitty set", Probe.csi("=1;1u")),
        ("vim % m probe", Probe.csi("0%m")),
        ("vim DCS z probe", Probe.dcs("zz")),
        ("mode 9", Probe.csi("?9h")),
        ("mode 1005", Probe.csi("?1005h")),
        ("mode 1015", Probe.csi("?1015l")),
        ("DECSCUSR 7", Probe.csi("7 q")),
        ("XTVERSION 1", Probe.csi(">1q")),
    ]

    @Test(arguments: 0 ..< ignored.count)
    func sequenceIsIgnored(index: Int) {
        let (name, bytes) = Self.ignored[index]
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(ScreenInput.text("ab") + Probe.csi("1;2H"))
        let before = TerminalScreenSnapshot.text(of: emulator.screen)
        let modes = emulator.screen.modes
        emulator.feed(bytes)
        #expect(emulator.ignoredSequenceCount == 1, "\(name)")
        #expect(emulator.unhandledSequenceCount == 0, "\(name)")
        #expect(emulator.takeReplies().isEmpty, "\(name)")
        #expect(emulator.screen.modes == modes, "\(name)")
        #expect(TerminalScreenSnapshot.text(of: emulator.screen) == before, "\(name)")
    }

    /// The vim startup probe from the T5 recording: `▽`, CPR, then `DCS z z ST` and `CSI 0 % m` written at a known
    /// position and another CPR, which shows the cursor did not move.
    @Test func vimProbeSequenceLeavesTheCursorWhereItWas() {
        var emulator = TerminalEmulator(columns: 80, rows: 24)
        let input = Probe.csi("3;1H") + Probe.dcs("zz") + Probe.csi("0%m") + Probe.csi("6n")
        emulator.feed(input)
        #expect(emulator.takeReplies() == Probe.bytes("^[[3;1R"))
        #expect(emulator.ignoredSequenceCount == 2)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func titleStackStaysUnhandledUntilRoundB() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("22;1t") + Probe.csi("23;2t"))
        #expect(emulator.unhandledSequenceCount == 2)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func otherLookalikesStayUnhandled() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(">5n") + Probe.csi("<c") + Probe.csi("?c") + Probe.csi("1%n") + Probe.csi("?2 q"))
        emulator.feed(Probe.csi("1$q") + Probe.csi("=5m") + Probe.csi("?1!p"))
        #expect(emulator.unhandledSequenceCount == 8)
        #expect(emulator.ignoredSequenceCount == 0)
        #expect(emulator.takeReplies().isEmpty)
    }
}
