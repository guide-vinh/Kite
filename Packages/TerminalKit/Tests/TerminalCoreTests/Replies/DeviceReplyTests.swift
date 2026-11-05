@testable import TerminalCore
import Testing

/// DA1, DA2, DA3, DSR and XTVERSION (TE-SEQ-23 … -25): exact reply bytes, 7-bit forms only.
struct DeviceReplyTests {
    private typealias Probe = ReplyProbe

    @Test(arguments: ["c", "0c"])
    func primaryDeviceAttributes(body: String) {
        #expect(Probe.replies(to: Probe.csi(body)) == Probe.bytes("^[[?62;22c"))
    }

    @Test(arguments: [">c", ">0c"])
    func secondaryDeviceAttributesClaimXterm277(body: String) {
        #expect(Probe.replies(to: Probe.csi(body)) == Probe.bytes("^[[>1;277;0c"))
    }

    @Test(arguments: ["=c", "=0c", "1c", ">1c"])
    func otherDeviceAttributesAreIgnoredWithoutReply(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func statusReportIsOK() {
        #expect(Probe.replies(to: Probe.csi("5n")) == Probe.bytes("^[[0n"))
    }

    @Test func cursorPositionReportIsOneBased() {
        let input = Probe.csi("3;7H") + Probe.csi("6n") + Probe.csi("?6n")
        #expect(Probe.replies(to: input) == Probe.bytes("^[[3;7R^[[?3;7R"))
    }

    @Test func cursorPositionIsRelativeToTheRegionUnderOriginMode() {
        let input = Probe.csi("3;5r") + Probe.csi("?6h") + Probe.csi("2;4H") + Probe.csi("6n") + Probe.csi("?6n")
        #expect(Probe.replies(to: input) == Probe.bytes("^[[2;4R^[[?2;4R"))
        let reset = Probe.csi("3;5r") + Probe.csi("?6h") + Probe.csi("2;4H") + Probe.csi("?6l") + Probe.csi("6n")
        #expect(Probe.replies(to: reset) == Probe.bytes("^[[1;1R"))
    }

    @Test func cursorPositionWithPendingWrapReportsTheLastColumn() {
        var emulator = TerminalEmulator(columns: 5, rows: 3)
        emulator.feed(ScreenInput.text("abcde"))
        #expect(emulator.screen.isWrapPending)
        emulator.feed(Probe.csi("6n"))
        #expect(emulator.takeReplies() == Probe.bytes("^[[1;5R"))
        #expect(emulator.screen.isWrapPending)
    }

    @Test(arguments: ["n", "0n", "1n", "15n", "?n", "?5n", "?15n", "?26n"])
    func otherStatusReportsAreIgnoredWithoutReply(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test(arguments: [">q", ">0q"])
    func versionWithoutIdentitySendsNothing(body: String) {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(Probe.csi(body))
        #expect(emulator.takeReplies().isEmpty)
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func versionAnswersTheConfiguredIdentity() {
        let configuration = TerminalEmulatorConfiguration(identity: TerminalIdentity(name: "Term", version: "1.2.3"))
        let replies = Probe.replies(to: Probe.csi(">q") + Probe.csi(">0q"), configuration: configuration)
        #expect(replies == Probe.bytes("^[P>|Term 1.2.3^[\\^[P>|Term 1.2.3^[\\"))
        let otherSelector = Probe.replies(to: Probe.csi(">1q"), configuration: configuration)
        #expect(otherSelector.isEmpty)
    }

    @Test func hostileIdentityIsFilteredAndCapped() {
        let hostileName = "A\u{1B}\\B\u{07}C\u{9C}é\u{0}D" + String(repeating: "x", count: 200)
        let identity = TerminalIdentity(name: hostileName, version: "9\u{1B}]0;\\")
        #expect(identity.name.hasPrefix("ABCD"))
        #expect(identity.name.count == TerminalLimits.maxIdentityFieldLength)
        #expect(identity.version == "9]0;")
        let replies = Probe.replies(
            to: Probe.csi(">q"),
            configuration: TerminalEmulatorConfiguration(identity: identity)
        )
        // ESC appears only in the DCS introducer and the final ST; `\` only in that ST.
        #expect(replies.filter { $0 == 0x1B }.count == 2)
        #expect(replies.filter { $0 == UInt8(ascii: "\\") }.count == 1)
        #expect(replies.allSatisfy { $0 == 0x1B || (0x20 ... 0x7E).contains($0) })
        #expect(replies.count == 2 + 2 + TerminalLimits.maxIdentityFieldLength + 1 + 4 + 2)
    }

    @Test func emptyVersionLeavesOutTheSpace() {
        let configuration = TerminalEmulatorConfiguration(identity: TerminalIdentity(name: "T", version: ""))
        #expect(Probe.replies(to: Probe.csi(">q"), configuration: configuration) == Probe.bytes("^[P>|T^[\\"))
    }
}
