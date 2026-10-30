import AppKit
@testable import TerminalKit
import Testing

/// The brief's input sequences (step 10), each in legacy mode and after `CSI > 1 u` / `CSI > 5 u` (plain text still
/// goes out as UTF-8 there). Exact bytes are asserted; the end result is checked on screen after a ZLE-like echo.
@MainActor
struct TerminalTextInputSequenceTests {
    private static let noReplacement = NSRange(location: NSNotFound, length: 0)
    private static let delete = [TerminalInputHarness.delete]

    private func run(
        _ mode: TerminalKeyboardMode,
        _ body: (TerminalInputHarness) throws -> Void
    ) throws -> TerminalInputHarness {
        let harness = try TerminalInputHarness(mode: mode)
        try body(harness)
        return harness
    }

    private func expectSequence(
        _ mode: TerminalKeyboardMode,
        bytes expected: [UInt8],
        line: String,
        _ body: (TerminalInputHarness) throws -> Void
    ) throws {
        let harness = try run(mode, body)
        #expect(
            harness.bytes == expected,
            "\(mode): \(String(decoding: harness.bytes, as: UTF8.self).debugDescription)"
        )
        #expect(harness.echoedScreenLine().screen == line, "\(mode)")
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func plainASCII(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("ab".utf8), line: "ab") { harness in
            try harness.keyDown("a", keyCode: 0)
            try harness.keyDown("b", keyCode: 11)
        }
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func telexDoubleAThroughBackspaceAndReplacement(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("a".utf8) + Self.delete + Array("â".utf8), line: "â") { harness in
            try harness.play(OpenKeyPushSequences.physical("a"), builder: .appKit)
            try harness.play(OpenKeyStep.replacement(deleting: 1, with: "â", fixBrowser: false), builder: .appKit)
        }
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes, [false, true])
    func tieengsBecomesTieng(mode: TerminalKeyboardMode, fixBrowser: Bool) throws {
        var steps = OpenKeyPushSequences.physical("tie")
        steps += OpenKeyStep.replacement(deleting: 1, with: "ê", fixBrowser: fixBrowser)
        steps += [.physical("n", keyCode: 45), .physical("g", keyCode: 5)]
        steps += OpenKeyStep.replacement(deleting: 3, with: "ếng", fixBrowser: fixBrowser)
        let harness = try run(mode) { try $0.play(steps, builder: .appKit) }
        #expect(harness.bytes == steps.flatMap(\.expectedBytes))
        #expect(harness.echoedScreenLine().screen == "tiếng")
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func multiCharacterReplacementInOneEvent(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("iế".utf8), line: "iế") { try $0.keyDown("iế") }
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func uppercaseWithShift(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("Ế".utf8), line: "Ế") { try $0.keyDown("Ế", modifiers: .shift) }
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func decomposedInputIsSentAsIs(mode: TerminalKeyboardMode) throws {
        let decomposed = "e\u{0302}\u{0301}"
        try expectSequence(mode, bytes: Array(decomposed.utf8), line: "ế") { try $0.keyDown(decomposed) }
    }

    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func markedTextCommitSendsOnlyTheCommittedText(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("â".utf8), line: "â") { harness in
            harness.view.setMarkedText(
                "a",
                selectedRange: NSRange(location: 1, length: 0),
                replacementRange: Self.noReplacement
            )
            harness.view.setMarkedText(
                "â",
                selectedRange: NSRange(location: 1, length: 0),
                replacementRange: Self.noReplacement
            )
            harness.view.insertText("â", replacementRange: Self.noReplacement)
        }
    }

    /// Was dropped by SwiftTerm (`insertText` only handles `NSString`): nothing reached the pty.
    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func attributedStringIsInserted(mode: TerminalKeyboardMode) throws {
        try expectSequence(mode, bytes: Array("ế".utf8), line: "ế") { harness in
            harness.view.insertText(NSAttributedString(string: "ế"), replacementRange: Self.noReplacement)
        }
    }

    /// Press-and-Hold: "a" (echoed by the shell, so the cursor moves), then the accent menu replaces it via a
    /// `replacementRange` ending at the cursor. SwiftTerm ignored the range, so the shell got "aâ".
    @Test(arguments: TerminalKeyboardMode.plainTextModes)
    func pressAndHoldReplacementDeletesTheReplacedCharacter(mode: TerminalKeyboardMode) throws {
        let harness = try TerminalInputHarness(mode: mode)
        var editor = LineEditorEcho()
        harness.view.insertText("a", replacementRange: Self.noReplacement)
        harness.feed(editor.consume(harness.bytes))
        let cursor = harness.view.selectedRange().location
        #expect(cursor == 1)
        let sentBefore = harness.bytes.count
        harness.view.insertText("â", replacementRange: NSRange(location: cursor - 1, length: 1))
        harness.feed(editor.consume(Array(harness.bytes.dropFirst(sentBefore))))
        #expect(harness.bytes == Array("a".utf8) + Self.delete + Array("â".utf8), "\(mode)")
        #expect(String(editor.line) == "â")
        #expect(harness.view.getTerminal().getCharacter(col: 0, row: 0) == "â")
    }

    /// A range that does not end at the cursor cannot be mapped to shell edits; it is ignored (text inserted).
    @Test func replacementRangeAwayFromTheCursorIsIgnored() throws {
        try expectSequence(.legacy, bytes: Array("ab".utf8), line: "ab") { harness in
            harness.view.insertText("a", replacementRange: Self.noReplacement)
            harness.view.insertText("b", replacementRange: NSRange(location: 0, length: 0))
        }
    }
}
