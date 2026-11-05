@testable import TerminalCore
import Testing

/// DEC and ANSI modes set and reset, each checked on `TerminalModes` and with DECRQM (TE-SEQ-13 … -20).
struct ModeTests {
    private typealias Probe = ReplyProbe

    /// The boolean DEC modes added in T7, with their power-on values.
    static let flagModes: [(mode: Int, powerOn: Bool)] = [
        (1, false), (5, false), (1004, false), (1007, true), (2004, false), (2026, false), (6, false), (7, true),
        (25, true),
    ]

    /// The `TerminalModes` flag of DEC mode `mode` (key paths are not `Sendable`, so a switch).
    private static func flag(_ mode: Int, in modes: TerminalModes) -> Bool? {
        switch mode {
        case 1: modes.applicationCursorKeys
        case 5: modes.reverseVideo
        case 1004: modes.focusReporting
        case 1007: modes.alternateScroll
        case 2004: modes.bracketedPaste
        case 2026: modes.synchronizedOutput
        case 6: modes.originMode
        case 7: modes.autowrap
        case 25: modes.cursorVisible
        default: nil
        }
    }

    @Test(arguments: 0 ..< flagModes.count)
    func flagModeSetsResetsAndReports(index: Int) {
        let (mode, powerOn) = Self.flagModes[index]
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        #expect(Self.flag(mode, in: emulator.screen.modes) == powerOn)
        emulator.feed(Probe.csi("?\(mode)$p"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[?\(mode);\(powerOn ? 1 : 2)$y"))
        emulator.feed(Probe.csi("?\(mode)h") + Probe.csi("?\(mode)$p"))
        #expect(Self.flag(mode, in: emulator.screen.modes) == true)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?\(mode);1$y"))
        emulator.feed(Probe.csi("?\(mode)l") + Probe.csi("?\(mode)$p"))
        #expect(Self.flag(mode, in: emulator.screen.modes) == false)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?\(mode);2$y"))
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func keypadModeFollowsDECKPAMAndDECKPNM() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(ScreenInput.esc("="))
        #expect(emulator.screen.modes.applicationKeypad)
        emulator.feed(ScreenInput.esc(">"))
        #expect(!emulator.screen.modes.applicationKeypad)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func cursorBlinkModeSetsTheBlinkOnly() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("6 q") + Probe.csi("?12h") + Probe.csi("?12$p"))
        #expect(emulator.cursorStyle == ScreenCursorStyle(shape: .bar, blinking: true))
        #expect(emulator.takeReplies() == Probe.bytes("^[[?12;1$y"))
        emulator.feed(Probe.csi("?12l") + Probe.csi("?12$p"))
        #expect(emulator.cursorStyle == ScreenCursorStyle(shape: .bar, blinking: false))
        #expect(emulator.takeReplies() == Probe.bytes("^[[?12;2$y"))
    }

    @Test func reverseVideoChangeNeedsAFullRedraw() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        _ = emulator.takeChanges()
        emulator.feed(Probe.csi("?5h"))
        #expect(emulator.takeChanges().needsFullRedraw)
        emulator.feed(Probe.csi("?5h"))
        #expect(!emulator.takeChanges().needsFullRedraw)
        emulator.feed(Probe.csi("?5l"))
        #expect(emulator.takeChanges().needsFullRedraw)
    }

    @Test(arguments: [4, 20])
    func ansiModeReports(mode: Int) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("\(mode)$p") + Probe.csi("\(mode)h") + Probe.csi("\(mode)$p"))
        #expect(mode == 4 ? emulator.screen.modes.insert : emulator.screen.modes.lineFeedNewLine)
        #expect(emulator.takeReplies() == Probe.bytes("^[[\(mode);2$y^[[\(mode);1$y"))
    }

    @Test(arguments: ["2", "12", "1000", "0", ""])
    func unknownANSIModeReportsNotRecognised(mode: String) {
        let number = mode.isEmpty ? "0" : mode
        #expect(Probe.replies(to: Probe.csi("\(mode)$p")) == Probe.bytes("^[[\(number);0$y"))
    }

    @Test(arguments: ["2", "9", "1005", "1015", "1001", "65535", "0", ""])
    func unknownOrIgnoredDECModeReportsNotRecognised(mode: String) {
        let number = mode.isEmpty ? "0" : mode
        #expect(Probe.replies(to: Probe.csi("?\(mode)$p")) == Probe.bytes("^[[?\(number);0$y"))
    }

    @Test func clampedModeNumberIsReportedAsDigits() {
        #expect(Probe.replies(to: Probe.csi("?99999999$p")) == Probe.bytes("^[[?65535;0$y"))
    }

    @Test func alternateScreenModesReportTheScreenShown() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        let request = Probe.csi("?47$p") + Probe.csi("?1047$p") + Probe.csi("?1048$p") + Probe.csi("?1049$p")
        emulator.feed(request)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?47;2$y^[[?1047;2$y^[[?1048;2$y^[[?1049;2$y"))
        emulator.feed(Probe.csi("?1049h") + request)
        #expect(emulator.takeReplies() == Probe.bytes("^[[?47;1$y^[[?1047;1$y^[[?1048;2$y^[[?1049;1$y"))
    }

    @Test(arguments: ["?9h", "?1005h", "?1015h", "?9l", "?1005;1015l"])
    func ignoredModesCountAsIgnored(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(body))
        #expect(emulator.screen.modes == TerminalModes())
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func mixedSequencesApplyKnownModesAndCountOnce() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi("?1;9;2004h"))
        #expect(emulator.screen.modes.applicationCursorKeys)
        #expect(emulator.screen.modes.bracketedPaste)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 0)
        emulator.feed(Probe.csi("?1;9;77l"))
        #expect(!emulator.screen.modes.applicationCursorKeys)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 1)
    }
}
