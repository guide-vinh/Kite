import AppKit
import Carbon.HIToolbox
import CoreKit
@testable import TerminalKit
import Testing

/// Shift-Return as a new line on the SwiftTerm view (FR-TERM-28), through the real key path (SwiftTerm's `keyDown` →
/// `interpretKeyEvents`, overridden by `KiteTerminalView`) with every byte recorded by `TerminalInputHarness`: ESC CR
/// with the setting on and no kitty keyboard flags pushed, SwiftTerm's own bytes with it off (recorded per mode),
/// Return unchanged, nothing while an input method composes. With kitty flags pushed: `SwiftTermShiftReturnKittyTests`
/// (FR-TERM-33).
@MainActor
struct SwiftTermShiftReturnTests {
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let escape: UInt8 = 0x1B
    private static let returnKey = UInt16(kVK_Return)

    private func harness(_ mode: TerminalKeyboardMode, shiftReturn: Bool) throws -> TerminalInputHarness {
        let harness = try TerminalInputHarness(mode: mode)
        harness.session.terminalView.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: shiftReturn) }
        return harness
    }

    /// No kitty flags (legacy mode): ESC CR. With flags pushed SwiftTerm encodes the key itself
    /// (`SwiftTermShiftReturnKittyTests`).
    @Test func shiftReturnSendsEscapeReturnWhenOn() throws {
        let harness = try harness(.legacy, shiftReturn: true)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.escapeReturn)
    }

    /// Off: SwiftTerm's own bytes, as before this setting. Legacy mode: a plain CR. With a kitty keyboard mode pushed
    /// (Claude Code pushes `CSI > 5 u`), SwiftTerm reports the key as `CSI 13 ; 2 u`.
    @Test(arguments: [
        (TerminalKeyboardMode.legacy, "\r"),
        (TerminalKeyboardMode.kittyOne, "\u{1B}[13;2u"),
        (TerminalKeyboardMode.kittyFive, "\u{1B}[13;2u"),
        (TerminalKeyboardMode.kittyThirtyOne, "\u{1B}[13;2u"),
    ])
    func shiftReturnKeepsSwiftTermsBytesWhenOff(mode: TerminalKeyboardMode, expected: String) throws {
        let harness = try harness(mode, shiftReturn: false)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Array(expected.utf8))
    }

    @Test(arguments: [true, false])
    func returnIsUnchanged(setting: Bool) throws {
        let harness = try harness(.legacy, shiftReturn: setting)
        try harness.keyDown("\r", keyCode: Self.returnKey)
        #expect(harness.bytes == Self.carriageReturn)
    }

    /// Control- and Option-Shift-Return are not the new-line key: SwiftTerm's own bytes, the same with the setting on
    /// as
    /// off (Option-Shift-Return is Meta-Return with Option as Meta, ESC CR anyway; SwiftTerm sends nothing for
    /// Control-Shift-Return).
    @Test(arguments: [NSEvent.ModifierFlags([.shift, .option]), [.shift, .control]])
    func otherShiftReturnCombinationsKeepSwiftTermsBytes(modifiers: NSEvent.ModifierFlags) throws {
        let on = try harness(.legacy, shiftReturn: true)
        let off = try harness(.legacy, shiftReturn: false)
        try on.keyDown("\r", keyCode: Self.returnKey, modifiers: modifiers)
        try off.keyDown("\r", keyCode: Self.returnKey, modifiers: modifiers)
        #expect(on.bytes == off.bytes)
    }

    /// While an input method composes, Shift-Return goes to SwiftTerm's own handling: no ESC CR goes out.
    @Test func composingShiftReturnDoesNotSendEscapeReturn() throws {
        let harness = try harness(.legacy, shiftReturn: true)
        harness.view.setMarkedText(
            "a", selectedRange: NSRange(location: 1, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
        #expect(harness.view.hasMarkedText())
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(!harness.bytes.contains(Self.escape))
    }

    /// The view reads the behaviour at each key: a Settings change reaches an open tab without reopening it.
    @Test func switchChangeAppliesToTheOpenView() throws {
        let setting = InputBehaviorSwitch()
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.session.terminalView.inputBehavior = setting.read
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.carriageReturn)
        setting.value.shiftReturnSendsNewline = true
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.carriageReturn + Self.escapeReturn)
    }

    /// The provider hands every session's view the behaviour source, read live.
    @Test func providerPassesTheBehaviorToTheView() throws {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        let behavior = InputBehaviorSwitch(
            TerminalInputBehavior(shiftReturnSendsNewline: true, copiesOnSelect: true)
        )
        let provider = SwiftTermSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"), inputBehavior: behavior.read
        )
        let session = try #require(provider.makeSession(configuration: configuration) as? SwiftTermSession)
        #expect(session.terminalView.inputBehavior() == behavior.value)
        behavior.value.copiesOnSelect = false
        #expect(session.terminalView.inputBehavior().copiesOnSelect == false)
    }
}
