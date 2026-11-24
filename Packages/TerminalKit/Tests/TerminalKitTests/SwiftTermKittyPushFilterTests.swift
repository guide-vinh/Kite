import AppKit
import Carbon.HIToolbox
@testable import TerminalKit
import Testing

/// Step 50 x1a2: a kitty keyboard push that arrives as program OUTPUT (`dataReceived`, the pty path) never reaches
/// SwiftTerm, so its flags stay empty, the `CSI ? u` query gets no reply (a program's DA1-based check finds no
/// support), Control-C stays 0x03 and Shift-Return keeps Kite's ESC CR (setting on) / CR (off). Real key-downs into
/// the real session view; bytes from `TerminalInputHarness`.
@MainActor
struct SwiftTermKittyPushFilterTests {
    private nonisolated static let pushes = ["\u{1B}[>1u", "\u{1B}[>5u", "\u{1B}[>31u"]
    private static let query = "\u{1B}[?u"
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]

    private func harness(shiftReturn: Bool = true) throws -> TerminalInputHarness {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.session.terminalView.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: shiftReturn) }
        return harness
    }

    private func output(_ text: String, to harness: TerminalInputHarness) {
        harness.session.terminalView.dataReceived(slice: Array(text.utf8)[...])
    }

    @Test(arguments: pushes)
    func aPushFromTheProgramLeavesNoFlags(push: String) throws {
        let harness = try harness()
        output("before\(push)after", to: harness)
        #expect(harness.view.getTerminal().keyboardEnhancementFlags.isEmpty)
        #expect(harness.screenLine() == "beforeafter")
    }

    /// Fed straight into SwiftTerm the query is answered (`CSI ? 0 u`); from the program's output it is not.
    @Test func theQueryGetsNoReply() throws {
        let direct = try harness()
        direct.feed(Self.query)
        #expect(direct.bytes == Array("\u{1B}[?0u".utf8))
        let filtered = try harness()
        output(Self.query, to: filtered)
        #expect(filtered.bytes.isEmpty, "\(filtered.bytes)")
    }

    @Test(arguments: pushes)
    func controlCStaysTheInterruptByte(push: String) throws {
        let harness = try harness()
        output(push, to: harness)
        try harness.view.keyDown(with: SwiftTermKittyControlCTests.controlC(in: harness.window))
        #expect(harness.bytes == SwiftTermKittyControlCTests.interrupt, "\(push): \(harness.bytes)")
    }

    @Test(arguments: pushes, [true, false])
    func shiftReturnKeepsKitesBytes(push: String, setting: Bool) throws {
        let harness = try harness(shiftReturn: setting)
        output(push, to: harness)
        try harness.keyDown("\r", keyCode: UInt16(kVK_Return), modifiers: .shift)
        #expect(harness.bytes == (setting ? Self.escapeReturn : Self.carriageReturn), "\(push): \(harness.bytes)")
    }

    /// A push split over two chunks of output is still kept from SwiftTerm.
    @Test func aSplitPushLeavesNoFlags() throws {
        let harness = try harness()
        output("\u{1B}[>", to: harness)
        output("5u", to: harness)
        #expect(harness.view.getTerminal().keyboardEnhancementFlags.isEmpty)
    }
}
