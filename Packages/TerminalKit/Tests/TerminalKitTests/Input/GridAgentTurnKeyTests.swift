import AppKit
import Carbon.HIToolbox
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// G7 (FR-TERM-103), multi-line prompts: through the real key path, only a key that submits the line reaches the
/// agent-turn rule as a submit. ⇧↩ (a new line for Claude Code), ⌥↩ as Meta and ⌃J (Codex's new line) inside a
/// multi-line prompt, and ↩ while an input method composes, take no turn.
@MainActor
struct GridAgentTurnKeyTests {
    private static let returnKey = UInt16(kVK_Return)
    private static let keypadEnterKey = UInt16(kVK_ANSI_KeypadEnter)
    private static let jKey = UInt16(kVK_ANSI_J)

    /// Whether `press` arms a turn while a program has the foreground on the main screen.
    private func arms(_ press: (GridInputHarness) throws -> Void) throws -> Bool {
        let harness = try GridInputHarness.make(.legacy)
        harness.view.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: true) }
        var submitted: [[UInt8]] = []
        harness.view.onSubmitKey = { submitted.append($0) }
        try press(harness)
        #expect(!harness.bytes.isEmpty || harness.view.input.hasMarkedText, "the key sent its bytes")
        return submitted.contains { bytes in
            TerminalAgentTurnRule.armsTurn(bytes: bytes, isAlternateScreen: false, foreground: .program)
        }
    }

    @Test func returnAndKeypadEnterSubmit() throws {
        #expect(try arms { try $0.keyDown("\r", keyCode: Self.returnKey) })
        #expect(try arms { try $0.keyDown("\u{3}", keyCode: Self.keypadEnterKey, modifiers: .numericPad) })
    }

    @Test func newLineKeysOfAMultiLinePromptDoNot() throws {
        #expect(try !arms { try $0.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift) }, "⇧↩")
        #expect(try !arms { try $0.keyDown("\r", keyCode: Self.returnKey, modifiers: .option) }, "⌥↩ as Meta")
        #expect(try !arms { try $0.keyDown("\n", keyCode: Self.jKey, modifiers: .control) }, "⌃J")
    }

    @Test func returnWhileComposingDoesNot() throws {
        #expect(try !arms { harness in
            harness.view.setMarkedText(
                "a", selectedRange: NSRange(location: 1, length: 0), replacementRange: GridInputHarness.noReplacement
            )
            try harness.keyDown("\r", keyCode: Self.returnKey)
        })
    }
}
