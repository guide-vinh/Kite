import AppKit
import Carbon.HIToolbox
import CoreKit
@testable import TerminalKit
import Testing

/// Shift-Return as a new line on the own terminal (FR-TERM-28), through the real key path (`keyDown` →
/// `interpretKeyEvents` → `doCommand`): ESC CR with the setting on, a plain CR with it off (today's bytes), Return and
/// other Return combinations unchanged, nothing while an input method composes, and a switch change applies to the
/// open view at the next key.
@MainActor
struct GridShiftReturnTests {
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let escape: UInt8 = 0x1B
    private static let returnKey = UInt16(kVK_Return)
    private static let keypadEnterKey = UInt16(kVK_ANSI_KeypadEnter)

    private func harness(_ mode: TerminalKeyboardMode = .legacy, shiftReturn: Bool) throws -> GridInputHarness {
        let harness = try GridInputHarness.make(mode)
        harness.view.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: shiftReturn) }
        return harness
    }

    @Test(arguments: TerminalKeyboardMode.allCases)
    func shiftReturnSendsEscapeReturnWhenOn(mode: TerminalKeyboardMode) throws {
        let harness = try harness(mode, shiftReturn: true)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.escapeReturn)
    }

    /// Off: what Shift-Return sent before this setting existed, a plain CR in every mode (the emulator ignores a kitty
    /// keyboard push, T14).
    @Test(arguments: TerminalKeyboardMode.allCases)
    func shiftReturnSendsAPlainReturnWhenOff(mode: TerminalKeyboardMode) throws {
        let harness = try harness(mode, shiftReturn: false)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.carriageReturn)
    }

    @Test(arguments: [true, false])
    func returnIsUnchanged(setting: Bool) throws {
        let harness = try harness(shiftReturn: setting)
        try harness.keyDown("\r", keyCode: Self.returnKey)
        #expect(harness.bytes == Self.carriageReturn)
    }

    /// Caps Lock does not count; Control-, Option-Shift-Return and Shift-keypad Enter keep their own encodings: the
    /// same bytes with the setting on as off (Option-Shift-Return is Meta-Return with Option as Meta, ESC CR anyway).
    @Test func onlyShiftOnTheMainReturnKeyMatches() throws {
        let harness = try harness(shiftReturn: true)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: [.shift, .capsLock])
        #expect(harness.bytes == Self.escapeReturn)
        let keys: [(String, UInt16, NSEvent.ModifierFlags)] = [
            ("\r", Self.returnKey, [.shift, .control]), ("\r", Self.returnKey, [.shift, .option]),
            ("\u{3}", Self.keypadEnterKey, [.shift, .numericPad]),
        ]
        for (text, keyCode, modifiers) in keys {
            let off = try self.harness(shiftReturn: false)
            try off.keyDown(text, keyCode: keyCode, modifiers: modifiers)
            harness.clearBytes()
            try harness.keyDown(text, keyCode: keyCode, modifiers: modifiers)
            #expect(!harness.bytes.isEmpty)
            #expect(harness.bytes == off.bytes)
        }
    }

    /// While an input method composes, Shift-Return belongs to the composition: no ESC CR goes out.
    @Test func composingShiftReturnDoesNotSendEscapeReturn() throws {
        let harness = try harness(shiftReturn: true)
        harness.view.setMarkedText(
            "a", selectedRange: NSRange(location: 1, length: 0), replacementRange: GridInputHarness.noReplacement
        )
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(!harness.bytes.contains(Self.escape))
        harness.view.unmarkText()
        #expect(harness.bytes == Array("a".utf8))
    }

    /// The view reads the behaviour at each key: a Settings change reaches an open tab without reopening it.
    @Test func switchChangeAppliesToTheOpenView() throws {
        let setting = InputBehaviorSwitch()
        let harness = try GridInputHarness()
        harness.view.inputBehavior = setting.read
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.carriageReturn)
        setting.value.shiftReturnSendsNewline = true
        harness.clearBytes()
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        #expect(harness.bytes == Self.escapeReturn)
    }

    /// The provider hands every session's view the behaviour source, read live.
    @Test func providerPassesTheBehaviorToTheView() throws {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        let behavior = InputBehaviorSwitch(
            TerminalInputBehavior(shiftReturnSendsNewline: true, copiesOnSelect: true)
        )
        let provider = KiteTerminalSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"), inputBehavior: behavior.read
        )
        let session = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(session.gridView.inputBehavior() == behavior.value)
        behavior.value.shiftReturnSendsNewline = false
        #expect(session.gridView.inputBehavior().shiftReturnSendsNewline == false)
    }

    @Test func defaultBehaviorIsOff() {
        #expect(TerminalInputBehavior() == TerminalInputBehavior(shiftReturnSendsNewline: false, copiesOnSelect: false))
        #expect(TerminalShiftReturn.newlineBytes == Self.escapeReturn)
    }
}
