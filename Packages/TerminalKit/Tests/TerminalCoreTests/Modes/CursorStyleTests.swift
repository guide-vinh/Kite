@testable import TerminalCore
import Testing

/// DECSCUSR (`CSI Ps SP q`, TE-SEQ-21) and the configured default cursor style.
struct CursorStyleTests {
    private typealias Probe = ReplyProbe

    static let styles: [(number: Int, style: ScreenCursorStyle)] = [
        (1, ScreenCursorStyle(shape: .block, blinking: true)),
        (2, ScreenCursorStyle(shape: .block, blinking: false)),
        (3, ScreenCursorStyle(shape: .underline, blinking: true)),
        (4, ScreenCursorStyle(shape: .underline, blinking: false)),
        (5, ScreenCursorStyle(shape: .bar, blinking: true)),
        (6, ScreenCursorStyle(shape: .bar, blinking: false)),
    ]

    @Test func powerOnIsABlinkingBlock() {
        #expect(TerminalDefaults.cursorStyle == ScreenCursorStyle(shape: .block, blinking: true))
        #expect(TerminalEmulator(columns: 4, rows: 2).cursorStyle == TerminalDefaults.cursorStyle)
    }

    @Test(arguments: 0 ..< styles.count)
    func numberSelectsTheStyle(index: Int) {
        let (number, style) = Self.styles[index]
        var emulator = TerminalEmulator(columns: 4, rows: 2)
        emulator.feed(Probe.csi("\(number) q"))
        #expect(emulator.cursorStyle == style)
        #expect(style.decscusrNumber == number)
        #expect(ScreenCursorStyle(decscusr: number) == style)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test(arguments: ["0 q", " q"])
    func zeroSelectsTheConfiguredDefault(body: String) {
        let configured = ScreenCursorStyle(shape: .underline, blinking: false)
        var emulator = TerminalEmulator(
            columns: 4,
            rows: 2,
            configuration: TerminalEmulatorConfiguration(defaultCursorStyle: configured)
        )
        #expect(emulator.cursorStyle == configured)
        emulator.feed(Probe.csi("5 q") + Probe.csi(body))
        #expect(emulator.cursorStyle == configured)
    }

    @Test(arguments: ["7 q", "65535 q"])
    func otherNumbersAreIgnored(body: String) {
        var emulator = TerminalEmulator(columns: 4, rows: 2)
        emulator.feed(Probe.csi("3 q") + Probe.csi(body))
        #expect(emulator.cursorStyle == ScreenCursorStyle(shape: .underline, blinking: true))
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(ScreenCursorStyle(decscusr: 0) == nil)
        #expect(ScreenCursorStyle(decscusr: 7) == nil)
    }

    @Test func configurationChangeMovesAnUnchangedCursorOnly() {
        var emulator = TerminalEmulator(columns: 4, rows: 2)
        let bar = ScreenCursorStyle(shape: .bar, blinking: false)
        emulator.configuration.defaultCursorStyle = bar
        #expect(emulator.cursorStyle == bar)
        emulator.feed(Probe.csi("3 q"))
        emulator.configuration.defaultCursorStyle = TerminalDefaults.cursorStyle
        #expect(emulator.cursorStyle == ScreenCursorStyle(shape: .underline, blinking: true))
        emulator.feed(Probe.csi("0 q"))
        #expect(emulator.cursorStyle == TerminalDefaults.cursorStyle)
    }

    @Test func configurationReportColorsCanBeUpdated() {
        var emulator = TerminalEmulator(columns: 4, rows: 2)
        #expect(emulator.configuration.reportColors == TerminalReportColors())
        #expect(emulator.configuration.clipboardWritePolicy == .deny)
        #expect(emulator.configuration.identity == nil)
        let dark = TerminalRGB(red: 30, green: 30, blue: 30)
        emulator.configuration.reportColors.background = dark
        #expect(emulator.configuration.reportColors.background == dark)
    }
}
