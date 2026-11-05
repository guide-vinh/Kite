@testable import TerminalCore
import Testing

/// The T7 snapshot header tokens appear only when not at their defaults, in the documented order.
struct ModeSnapshotTests {
    private typealias Probe = ReplyProbe

    private static func header(_ input: [UInt8], configuration: TerminalEmulatorConfiguration = .init()) -> String {
        var emulator = TerminalEmulator(columns: 4, rows: 1, configuration: configuration)
        emulator.feed(input)
        let text = TerminalScreenSnapshot.text(of: emulator.screen)
        return String(text.prefix { $0 != "\n" })
    }

    static let base = "size 4x1 cursor 1,1 visible screen=normal scrollback=0 region=1-1 modes=DECAWM,DECTCEM charset=B,B,G0"

    @Test func defaultsAddNothing() {
        #expect(Self.header([]) == Self.base)
        #expect(Self.header(Probe.csi("?1h") + Probe.csi("?1l") + Probe.csi("1 q")) == Self.base)
    }

    @Test func everyTokenInOrder() {
        let input = Probe.csi("?1;5;1002;1006;1004;2004;2026h") + Probe.csi("?1007l") + ScreenInput.esc("=") +
            Probe.csi("6 q")
        let expected = Self.base + " keys=DECCKM,DECKPAM mouse=1002,sgr report=1004,2004,2026,no-1007,DECSCNM" +
            " cursor-style=bar-steady"
        #expect(Self.header(input) == expected)
    }

    @Test func singleTokens() {
        #expect(Self.header(ScreenInput.esc("=")) == Self.base + " keys=DECKPAM")
        #expect(Self.header(Probe.csi("?1000h")) == Self.base + " mouse=1000")
        #expect(Self.header(Probe.csi("?1003h")) == Self.base + " mouse=1003")
        #expect(Self.header(Probe.csi("?1006h")) == Self.base + " mouse=sgr")
        #expect(Self.header(Probe.csi("?1007l")) == Self.base + " report=no-1007")
        #expect(Self.header(Probe.csi("?12l")) == Self.base + " cursor-style=block-steady")
        #expect(Self.header(Probe.csi("4 q")) == Self.base + " cursor-style=underline-steady")
        #expect(Self.header(Probe.csi("3 q")) == Self.base + " cursor-style=underline-blink")
    }

    @Test func cursorStyleIsComparedWithTheConfiguredDefault() {
        let configuration = TerminalEmulatorConfiguration(
            defaultCursorStyle: ScreenCursorStyle(shape: .bar, blinking: true)
        )
        #expect(Self.header([], configuration: configuration) == Self.base)
        #expect(Self.header(Probe.csi("1 q"), configuration: configuration) == Self.base + " cursor-style=block-blink")
    }
}
