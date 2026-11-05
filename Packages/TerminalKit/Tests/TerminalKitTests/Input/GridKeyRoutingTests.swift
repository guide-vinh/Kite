import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `keyDown` routing end to end (ADR 0031 D7, TE-IN-04/06): real `NSEvent`s through the view, literal bytes out.
@MainActor
struct GridKeyRoutingTests {
    private static let arrowFlags: NSEvent.ModifierFlags = [.numericPad, .function]
    private static let leftOption = NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.option.rawValue | 0x20)
    private static let rightOption = NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.option.rawValue | 0x40)

    @Test func arrowSendsNormalThenApplicationSequence() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\u{F700}", keyCode: 126, modifiers: Self.arrowFlags)
        #expect(harness.bytes == [0x1B, 0x5B, 0x41])
        harness.clearBytes()
        harness.feed("\u{1B}[?1h")
        try harness.keyDown("\u{F700}", keyCode: 126, modifiers: Self.arrowFlags)
        #expect(harness.bytes == [0x1B, 0x4F, 0x41])
    }

    @Test func controlCSendsETX() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\u{3}", ignoring: "c", keyCode: 8, modifiers: .control)
        #expect(harness.bytes == [0x03])
    }

    @Test func leftOptionIsMetaByDefault() throws {
        let harness = try GridInputHarness()
        #expect(harness.view.optionAsMeta == .left)
        try harness.keyDown("ƒ", ignoring: "f", keyCode: 3, modifiers: Self.leftOption)
        #expect(harness.bytes == [0x1B, 0x66])
    }

    @Test func rightOptionComposesThroughTheInputContext() throws {
        let harness = try GridInputHarness()
        // US layout: right Option + e is the acute dead key (no characters yet).
        try harness.keyDown("", ignoring: "e", keyCode: 14, modifiers: Self.rightOption)
        #expect(!harness.bytes.contains(0x1B))
    }

    @Test func optionAsMetaOffSendsNoEscape() throws {
        let harness = try GridInputHarness()
        harness.view.optionAsMeta = .off
        try harness.keyDown("ƒ", ignoring: "f", keyCode: 3, modifiers: Self.leftOption)
        #expect(!harness.bytes.contains(0x1B))
        #expect(harness.bytes == [0xC6, 0x92])
    }

    @Test func returnSendsCROrCRLFInNewLineMode() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\r", keyCode: 36)
        #expect(harness.bytes == [0x0D])
        harness.clearBytes()
        harness.feed("\u{1B}[20h")
        try harness.keyDown("\r", keyCode: 36)
        #expect(harness.bytes == [0x0D, 0x0A])
    }

    @Test func functionKeyF5() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\u{F708}", keyCode: 96, modifiers: .function)
        #expect(harness.bytes == [0x1B, 0x5B, 0x31, 0x35, 0x7E])
    }

    @Test func shiftTabSendsBackTab() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\u{19}", keyCode: 48, modifiers: .shift)
        #expect(harness.bytes == [0x1B, 0x5B, 0x5A])
    }

    @Test func tabAndBackspaceGoThroughTheInputContext() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\t", keyCode: 48)
        try harness.keyDown("\u{7F}", keyCode: 51)
        #expect(harness.bytes == [0x09, 0x7F])
    }

    @Test func escapeIsSentDirectly() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("\u{1B}", keyCode: 53)
        #expect(harness.bytes == [0x1B])
    }

    @Test func keypadDigitIsTextInNumericModeAndSS3InApplicationMode() throws {
        let harness = try GridInputHarness()
        try harness.keyDown("1", keyCode: 83, modifiers: .numericPad)
        #expect(harness.bytes == [0x31])
        harness.clearBytes()
        harness.feed("\u{1B}=")
        try harness.keyDown("1", keyCode: 83, modifiers: .numericPad)
        #expect(harness.bytes == [0x1B, 0x4F, 0x71])
    }

    @Test func synthesisedCommandWithoutAKeyEventMapsItsSelector() throws {
        let harness = try GridInputHarness()
        harness.view.doCommand(by: #selector(NSResponder.insertBacktab(_:)))
        harness.view.doCommand(by: #selector(NSResponder.moveLeft(_:)))
        harness.view.doCommand(by: #selector(NSResponder.selectAll(_:)))
        #expect(harness.bytes == [0x1B, 0x5B, 0x5A, 0x1B, 0x5B, 0x44])
    }
}
