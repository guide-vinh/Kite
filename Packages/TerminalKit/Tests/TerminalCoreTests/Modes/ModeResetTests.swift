@testable import TerminalCore
import Testing

/// RIS sets every mode and the cursor style back to power-on; DECSTR follows the VT510 soft reset table and keeps
/// the xterm extension modes and the cursor style.
struct ModeResetTests {
    private typealias Probe = ReplyProbe

    /// Every T7 mode away from its power-on value, plus a cursor style.
    static let everything = Probe.csi("?1;5;1003;1006;1004;2004;2026h") + Probe.csi("?1007l") + ScreenInput.esc("=") +
        Probe.csi("4 q")

    @Test func risRestoresPowerOn() {
        let configuration = TerminalEmulatorConfiguration(
            defaultCursorStyle: ScreenCursorStyle(shape: .bar, blinking: false)
        )
        var emulator = TerminalEmulator(columns: 10, rows: 3, configuration: configuration)
        emulator.feed(Self.everything)
        #expect(emulator.screen.modes != TerminalModes())
        emulator.feed(ScreenInput.esc("c"))
        #expect(emulator.screen.modes == TerminalModes())
        #expect(emulator.cursorStyle == configuration.defaultCursorStyle)
        #expect(emulator.configuration == configuration)
    }

    @Test func softResetResetsCursorKeysAndKeypadOnly() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Self.everything)
        var expected = emulator.screen.modes
        emulator.feed(Probe.csi("!p"))
        expected.applicationCursorKeys = false
        expected.applicationKeypad = false
        expected.autowrap = false
        #expect(emulator.screen.modes == expected)
        #expect(expected.reverseVideo)
        #expect(expected.mouseTracking == .anyEvent)
        #expect(expected.mouseEncoding == .sgr)
        #expect(!expected.alternateScroll)
        #expect(emulator.cursorStyle == ScreenCursorStyle(shape: .underline, blinking: false))
    }
}
