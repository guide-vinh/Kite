@testable import TerminalCore
import Testing

/// DEC private mode 2031 and `CSI ? 996 n` (brief KX-04, Contour's dark/light mode protocol): the query is answered
/// with `CSI ? 997 ; 1 n` (dark) or `CSI ? 997 ; 2 n` (light) from the report background; with 2031 set a
/// configuration update that flips the scheme sends the same report, and nothing else does.
struct ColorSchemeReportTests {
    private static let black = TerminalRGB(red: 0, green: 0, blue: 0)
    private static let white = TerminalRGB(red: 0xFF, green: 0xFF, blue: 0xFF)
    private static let darkReport = ReplyProbe.bytes("^[[?997;1n")
    private static let lightReport = ReplyProbe.bytes("^[[?997;2n")
    private static let query = ReplyProbe.csi("?996n")
    private static let setMode = ReplyProbe.csi("?2031h")
    private static let resetMode = ReplyProbe.csi("?2031l")

    private static func configuration(background: TerminalRGB) -> TerminalEmulatorConfiguration {
        TerminalEmulatorConfiguration(reportColors: TerminalReportColors(background: background))
    }

    private static func emulator(background: TerminalRGB) -> TerminalEmulator {
        TerminalEmulator(columns: 20, rows: 6, configuration: configuration(background: background))
    }

    /// Sets the report background as a theme change does.
    private static func setBackground(_ background: TerminalRGB, on emulator: inout TerminalEmulator) {
        var configuration = emulator.configuration
        configuration.reportColors.background = background
        emulator.configuration = configuration
    }

    @Test func queryIsAnsweredFromTheBackground() {
        #expect(ReplyProbe.replies(to: Self.query, configuration: Self.configuration(background: Self.black))
            == Self.darkReport)
        #expect(ReplyProbe.replies(to: Self.query, configuration: Self.configuration(background: Self.white))
            == Self.lightReport)
        // The default report background is white.
        #expect(ReplyProbe.replies(to: Self.query) == Self.lightReport)
    }

    /// The query is answered whether or not 2031 is set; it is not a mode-gated report.
    @Test func queryIsAnsweredWithTheModeSet() {
        var emulator = Self.emulator(background: Self.black)
        emulator.feed(Self.setMode + Self.query)
        #expect(emulator.takeReplies() == Self.darkReport)
    }

    /// WCAG 2 crossover: white text contrasts better below ≈ 0.179, black text above.
    @Test(arguments: [
        (TerminalRGB(red: 0x1E, green: 0x1E, blue: 0x1E), TerminalColorScheme.dark),
        (TerminalRGB(red: 0x75, green: 0x75, blue: 0x75), .dark),
        (TerminalRGB(red: 0x76, green: 0x76, blue: 0x76), .light),
        (TerminalRGB(red: 0xFD, green: 0xF6, blue: 0xE3), .light),
        (TerminalRGB(red: 0x00, green: 0x00, blue: 0xFF), .dark),
        (TerminalRGB(red: 0x00, green: 0xFF, blue: 0x00), .light),
    ])
    func schemeFollowsRelativeLuminance(background: TerminalRGB, scheme: TerminalColorScheme) {
        #expect(TerminalColorScheme(background: background) == scheme)
    }

    @Test func modeSetsResetsAndIsReportedByDECRQM() {
        var emulator = Self.emulator(background: Self.black)
        #expect(!emulator.screen.modes.colorSchemeReporting)
        emulator.feed(ReplyProbe.csi("?2031$p"))
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[[?2031;2$y"))
        emulator.feed(Self.setMode)
        #expect(emulator.screen.modes.colorSchemeReporting)
        #expect(emulator.takeReplies().isEmpty, "setting the mode sends no report")
        emulator.feed(ReplyProbe.csi("?2031$p"))
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[[?2031;1$y"))
        emulator.feed(Self.resetMode + ReplyProbe.csi("?2031$p"))
        #expect(!emulator.screen.modes.colorSchemeReporting)
        #expect(emulator.takeReplies() == ReplyProbe.bytes("^[[?2031;2$y"))
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func flipWithTheModeSetIsReportedOnce() {
        var emulator = Self.emulator(background: Self.black)
        emulator.feed(Self.setMode)
        Self.setBackground(Self.white, on: &emulator)
        #expect(emulator.takeReplies() == Self.lightReport)
        Self.setBackground(Self.black, on: &emulator)
        #expect(emulator.takeReplies() == Self.darkReport)
    }

    /// A theme change that keeps the darkness, or touches only the foreground or cursor, sends nothing.
    @Test func sameSchemeUpdateSendsNothing() {
        var emulator = Self.emulator(background: Self.black)
        emulator.feed(Self.setMode)
        Self.setBackground(TerminalRGB(red: 0x1E, green: 0x1E, blue: 0x2E), on: &emulator)
        var configuration = emulator.configuration
        configuration.reportColors.foreground = Self.black
        configuration.reportColors.cursor = Self.white
        emulator.configuration = configuration
        emulator.configuration = configuration
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test func flipWithoutTheModeSendsNothing() {
        var emulator = Self.emulator(background: Self.black)
        Self.setBackground(Self.white, on: &emulator)
        emulator.feed(Self.setMode + Self.resetMode)
        Self.setBackground(Self.black, on: &emulator)
        #expect(emulator.takeReplies().isEmpty)
    }

    /// RIS resets 2031 (every mode back to power-on); DECSTR keeps it, like the other xterm extension modes.
    @Test func risResetsTheModeAndDECSTRKeepsIt() {
        var emulator = Self.emulator(background: Self.black)
        emulator.feed(Self.setMode + ReplyProbe.csi("!p"))
        #expect(emulator.screen.modes.colorSchemeReporting)
        emulator.feed(ScreenInput.esc("c"))
        #expect(!emulator.screen.modes.colorSchemeReporting)
        Self.setBackground(Self.white, on: &emulator)
        #expect(emulator.takeReplies().isEmpty)
    }

    /// The report holds only fixed bytes: parameters after 996 change nothing in it (T18).
    @Test func reportIgnoresProgramParameters() {
        let replies = ReplyProbe.replies(
            to: ReplyProbe.csi("?996;12345n"),
            configuration: Self.configuration(background: Self.black)
        )
        #expect(replies == Self.darkReport)
    }
}
