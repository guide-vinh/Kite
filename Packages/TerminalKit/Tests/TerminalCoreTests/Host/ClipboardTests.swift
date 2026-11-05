@testable import TerminalCore
import Testing

/// OSC 52 (TE-SEQ-34, TE-SEC-01, -02; brief T7 round B item 1).
struct ClipboardTests {
    private static let allow = TerminalEmulatorConfiguration(clipboardWritePolicy: .allow)
    /// "héllo" in base64.
    private static let encoded = "aMOpbGxv"

    @Test func writeIsDeniedByDefault() {
        var emulator = OSCInput.emulator(OSCInput.bel("52;c;" + Self.encoded))
        #expect(emulator.takeHostChanges().clipboardWrite == nil)
        #expect(emulator.screen.blockedClipboardWriteCount == 1)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.takeReplies().isEmpty)
    }

    @Test(arguments: ["c", "", "pc", "s0c"])
    func allowedWriteReachesTheHost(selection: String) {
        var emulator = OSCInput.emulator(OSCInput.st("52;\(selection);" + Self.encoded), configuration: Self.allow)
        #expect(emulator.takeHostChanges() == TerminalHostChanges(clipboardWrite: "héllo"))
        #expect(emulator.takeHostChanges().clipboardWrite == nil)
        #expect(emulator.ignoredSequenceCount == 0)
        #expect(emulator.screen.blockedClipboardWriteCount == 0)
    }

    @Test func lastAllowedWriteWins() {
        var emulator = OSCInput.emulator(
            OSCInput.bel("52;c;YQ==") + OSCInput.bel("52;c;Yg=="),
            configuration: Self.allow
        )
        #expect(emulator.takeHostChanges().clipboardWrite == "b")
    }

    @Test(arguments: [TerminalEmulatorConfiguration(), ClipboardTests.allow])
    func readIsNeverAnswered(configuration: TerminalEmulatorConfiguration) {
        var emulator = OSCInput.emulator(
            OSCInput.bel("52;c;?") + OSCInput.st("52;;?") + OSCInput.bel("52;p;?"),
            configuration: configuration
        )
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.takeHostChanges().clipboardWrite == nil)
        #expect(emulator.screen.blockedClipboardReadCount == 3)
        #expect(emulator.ignoredSequenceCount == 3)
    }

    @Test(arguments: [
        "52;p;YQ==", // primary selection only
        "52;c;not base64!", // invalid base64
        "52;c;YQ", // missing padding
        "52;c;", // empty data
        "52;c", // no data field
        "52", // nothing
    ])
    func badWritesAreIgnoredEvenWhenAllowed(body: String) {
        var emulator = OSCInput.emulator(OSCInput.bel(body), configuration: Self.allow)
        #expect(emulator.takeHostChanges().clipboardWrite == nil)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func nonUTF8DataIsIgnoredEvenWhenAllowed() {
        // 0xFF 0xFE 0x41: not UTF-8.
        var emulator = OSCInput.emulator(OSCInput.bel("52;c;//5B"), configuration: Self.allow)
        #expect(emulator.takeHostChanges().clipboardWrite == nil)
        #expect(emulator.ignoredSequenceCount == 1)
    }
}
