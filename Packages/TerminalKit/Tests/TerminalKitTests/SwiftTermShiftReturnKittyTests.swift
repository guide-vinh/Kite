import AppKit
import Carbon.HIToolbox
@testable import TerminalKit
import Testing

/// Step 50 A1 (FR-TERM-33): Shift-Return on the SwiftTerm view once the program has pushed kitty keyboard flags
/// (`Terminal.keyboardEnhancementFlags` not empty). Kite does not take the key then: SwiftTerm's own kitty encoding
/// goes out, `CSI 13 ; 2 u` (Shift+Enter, which a crossterm TUI such as Codex reads as Shift+Enter; ESC CR reads as
/// Alt+Enter there), with the setting on as with it off. Popping the flags (`CSI < u`) or a buffer without flags (the
/// alternate screen keeps its own stack) brings back ESC CR (setting on) or CR (off). Real key-downs through
/// `keyDown`, bytes from `TerminalInputHarness`. The flags are fed straight into SwiftTerm (`feed`): from a program's
/// output they never reach it (x1a2, `TerminalKittyKeyboardFilter`, `SwiftTermKittyPushFilterTests`), so this pins
/// the guard and SwiftTerm's own encoding.
@MainActor
struct SwiftTermShiftReturnKittyTests {
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    /// `CSI 13 ; 2 u`: key 13 (Enter), modifiers 1 + Shift (1).
    private static let kittyShiftEnter = Array("\u{1B}[13;2u".utf8)
    private static let pop = "\u{1B}[<u"
    private static let alternateScreenOn = "\u{1B}[?1049h"
    private static let returnKey = UInt16(kVK_Return)

    private func harness(_ mode: TerminalKeyboardMode, shiftReturn: Bool) throws -> TerminalInputHarness {
        let harness = try TerminalInputHarness(mode: mode)
        harness.session.terminalView.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: shiftReturn) }
        return harness
    }

    private func shiftReturn(_ harness: TerminalInputHarness) throws {
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
    }

    @Test(arguments: [TerminalKeyboardMode.kittyOne, .kittyFive, .kittyThirtyOne], [true, false])
    func pushedFlagsSendSwiftTermsKittyEncoding(mode: TerminalKeyboardMode, setting: Bool) throws {
        let harness = try harness(mode, shiftReturn: setting)
        #expect(!harness.view.getTerminal().keyboardEnhancementFlags.isEmpty)
        try shiftReturn(harness)
        #expect(harness.bytes == Self.kittyShiftEnter, "\(mode) setting \(setting): \(harness.bytes)")
    }

    @Test(arguments: [TerminalKeyboardMode.kittyOne, .kittyFive, .kittyThirtyOne], [true, false])
    func poppedFlagsBringBackTheLegacyBytes(mode: TerminalKeyboardMode, setting: Bool) throws {
        let harness = try harness(mode, shiftReturn: setting)
        try shiftReturn(harness)
        harness.feed(Self.pop)
        #expect(harness.view.getTerminal().keyboardEnhancementFlags.isEmpty)
        try shiftReturn(harness)
        let legacy = setting ? Self.escapeReturn : Self.carriageReturn
        #expect(harness.bytes == Self.kittyShiftEnter + legacy, "\(mode) setting \(setting): \(harness.bytes)")
    }

    /// Flags pushed on the main screen do not apply on the alternate screen (its own stack, empty): ESC CR there.
    @Test func theAlternateScreenWithoutFlagsSendsEscapeReturn() throws {
        let harness = try harness(.kittyFive, shiftReturn: true)
        harness.feed(Self.alternateScreenOn)
        #expect(harness.view.getTerminal().keyboardEnhancementFlags.isEmpty)
        try shiftReturn(harness)
        #expect(harness.bytes == Self.escapeReturn)
    }

    /// While an input method composes, the key stays with the composition and SwiftTerm, flags or not: Kite sends no
    /// ESC CR of its own.
    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyFive])
    func compositionStillWins(mode: TerminalKeyboardMode) throws {
        let harness = try harness(mode, shiftReturn: true)
        harness.view.setMarkedText(
            "a", selectedRange: NSRange(location: 1, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        #expect(harness.view.hasMarkedText())
        try shiftReturn(harness)
        #expect(!harness.bytes.starts(with: Self.escapeReturn), "\(mode): \(harness.bytes)")
    }
}
