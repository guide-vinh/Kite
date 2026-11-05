@testable import TerminalCore
import Testing

/// Mouse tracking 1000/1002/1003 and SGR encoding 1006 (TE-SEQ-15): setting one selects it, resetting the active
/// one turns tracking off, resetting an inactive one changes nothing.
struct MouseModeTests {
    private typealias Probe = ReplyProbe

    static let trackingModes: [(mode: Int, tracking: MouseTrackingMode)] = [
        (1000, .normal), (1002, .buttonEvent), (1003, .anyEvent),
    ]

    @Test(arguments: 0 ..< trackingModes.count)
    func settingSelectsAndResettingTurnsOff(index: Int) {
        let (mode, tracking) = Self.trackingModes[index]
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        #expect(emulator.screen.modes.mouseTracking == .off)
        emulator.feed(Probe.csi("?\(mode)h"))
        #expect(emulator.screen.modes.mouseTracking == tracking)
        emulator.feed(Probe.csi("?1000$p") + Probe.csi("?1002$p") + Probe.csi("?1003$p"))
        let states = Self.trackingModes.map { "^[[?\($0.mode);\($0.mode == mode ? 1 : 2)$y" }.joined()
        #expect(emulator.takeReplies() == Probe.bytes(states))
        emulator.feed(Probe.csi("?\(mode)l"))
        #expect(emulator.screen.modes.mouseTracking == .off)
    }

    @Test func laterModeReplacesTheEarlierOne() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("?1000h") + Probe.csi("?1002h"))
        #expect(emulator.screen.modes.mouseTracking == .buttonEvent)
        emulator.feed(Probe.csi("?1006;1000h"))
        #expect(emulator.screen.modes.mouseTracking == .normal)
    }

    @Test func resettingAnInactiveModeChangesNothing() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("?1002h") + Probe.csi("?1000l") + Probe.csi("?1003l"))
        #expect(emulator.screen.modes.mouseTracking == .buttonEvent)
        emulator.feed(Probe.csi("?1002l"))
        #expect(emulator.screen.modes.mouseTracking == .off)
    }

    @Test func sgrEncodingIsIndependentOfTracking() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("?1006h") + Probe.csi("?1006$p"))
        #expect(emulator.screen.modes.mouseEncoding == .sgr)
        #expect(emulator.screen.modes.mouseTracking == .off)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?1006;1$y"))
        emulator.feed(Probe.csi("?1003h") + Probe.csi("?1003l"))
        #expect(emulator.screen.modes.mouseEncoding == .sgr)
        emulator.feed(Probe.csi("?1006l") + Probe.csi("?1006$p"))
        #expect(emulator.screen.modes.mouseEncoding == .legacy)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?1006;2$y"))
    }

    /// The order vim sends at startup (T5 recording): `?1006;1000h`, then `?1002h`.
    @Test func vimStartupSequence() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("?1006;1000h") + Probe.csi("?1002h"))
        #expect(emulator.screen.modes.mouseTracking == .buttonEvent)
        #expect(emulator.screen.modes.mouseEncoding == .sgr)
        #expect(emulator.unhandledSequenceCount == 0)
    }
}
