import AppKit
import Foundation
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// BASICS3 T21: Apple's Vietnamese Telex reads back the letters before the insertion point
/// (`attributedSubstring(forProposedRange:actualRange:)`) and replaces them through `insertText`'s `replacementRange`.
/// Without the read-back it inserts the raw keys ("tieengs" instead of "tiếng"); hosted run 48454799649 row T21.
@MainActor
@Suite(.mainActorHeavy)
struct GridTelexReadBackTests {
    private static let none = GridInputHarness.noReplacement
    private static let delete = [VietnameseTypingFixture.delete]

    /// What the input method reads: the `length` units just before the insertion point, or nil.
    private static func readBack(_ harness: GridInputHarness, length: Int) -> String? {
        let cursor = harness.view.selectedRange().location
        let range = NSRange(location: cursor - length, length: length)
        return harness.view.attributedSubstring(forProposedRange: range, actualRange: nil)?.string
    }

    /// Plays Telex the way the input method does: type, read back, replace what was read.
    private static func telex(_ harness: GridInputHarness, read length: Int, expect read: String, write: String) {
        #expect(readBack(harness, length: length) == read)
        let cursor = harness.view.selectedRange().location
        harness.view.insertText(write, replacementRange: NSRange(location: cursor - length, length: length))
    }

    @Test func typedLettersAreReadBackAndReplaced() throws {
        let harness = try GridInputHarness()
        for letter in ["t", "i", "e"] {
            harness.view.insertText(letter, replacementRange: Self.none)
        }
        Self.telex(harness, read: 1, expect: "e", write: "ê")
        harness.view.insertText("n", replacementRange: Self.none)
        harness.view.insertText("g", replacementRange: Self.none)
        Self.telex(harness, read: 5, expect: "tiêng", write: "tiếng")
        let expected = Array("tie".utf8) + Self.delete + Array("ê".utf8) + Array("ng".utf8)
            + Array(repeating: VietnameseTypingFixture.delete, count: 5) + Array("tiếng".utf8)
        #expect(harness.bytes == expected)
        #expect(Self.readBack(harness, length: 5) == "tiếng")
    }

    @Test func aRangeReachingBeforeTheTypedTextGivesOnlyTheTypedPart() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ab", replacementRange: Self.none)
        var actual = NSRange(location: NSNotFound, length: 0)
        let cursor = harness.view.selectedRange().location
        let text = harness.view.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: cursor + 4), actualRange: &actual
        )
        #expect(text?.string == "ab")
        #expect(actual == NSRange(location: cursor - 2, length: 2))
    }

    @Test func returnForgetsTheLine() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("abc", replacementRange: Self.none)
        harness.view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(Self.readBack(harness, length: 1) == nil)
    }

    @Test func backspaceDropsTheLastLetter() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("abc", replacementRange: Self.none)
        harness.view.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        #expect(Self.readBack(harness, length: 2) == "ab")
    }

    @Test func nothingIsReadBackWhileComposing() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ab", replacementRange: Self.none)
        harness.view.setMarkedText("c", selectedRange: NSRange(location: 1, length: 0), replacementRange: Self.none)
        #expect(Self.readBack(harness, length: 1) == nil)
    }

    /// Replays Apple's Telex as the hosted probe logged it (TELEX2, run 48707237312 P-kite2): for each key it reads the
    /// insertion point and the word before it (`attributedSubstring`), then writes the new word over that range, so
    /// "echo tieengs Vieetj" reaches the shell as "echo tiếng Việt".
    @Test func telexRewritesTheWordItReadsBack() throws {
        let harness = try GridInputHarness()
        var editor = LineEditorEcho()
        let steps: [(read: String, write: String)] = [
            ("", "e"), ("e", "ec"), ("ec", "ech"), ("ech", "echo"), ("", " "),
            ("", "t"), ("t", "ti"), ("ti", "tie"), ("tie", "tiê"), ("tiê", "tiên"), ("tiên", "tiêng"),
            ("tiêng", "tiếng"), ("", " "), ("", "V"), ("V", "Vi"), ("Vi", "Vie"), ("Vie", "Viê"), ("Viê", "Viêt"),
            ("Viêt", "Việt"),
        ]
        for step in steps {
            let read = (step.read as NSString).length
            if read > 0 {
                Self.telex(harness, read: read, expect: step.read, write: step.write)
            } else {
                harness.view.insertText(step.write, replacementRange: Self.none)
            }
        }
        harness.feed(editor.consume(harness.bytes))
        #expect(String(editor.line) == "echo tiếng Việt")
    }
}
