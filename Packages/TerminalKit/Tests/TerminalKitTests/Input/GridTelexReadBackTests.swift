import AppKit
import Foundation
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// BASICS3 T21: Apple's Vietnamese Telex reads back the text before the insertion point (`attributedString()`, also
/// `attributedSubstring(forProposedRange:actualRange:)`) and replaces it through `insertText`'s `replacementRange`.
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

    /// As the hosted probe saw Apple's Telex (run 48484257546): it reads `attributedString()` and rewrites the word
    /// before the insertion point with each key ("t", then "ti" over {0,1}, "tie" over {0,2}, "tiê" over {0,3}).
    private static func telexKey(_ harness: GridInputHarness, word: String) {
        let document = harness.view.attributedString().string as NSString
        let space = document.range(of: " ", options: .backwards)
        let start = space.location == NSNotFound ? 0 : NSMaxRange(space)
        let replaced = NSRange(location: start, length: document.length - start)
        harness.view.insertText(word, replacementRange: replaced.length == 0 ? Self.none : replaced)
    }

    @Test func telexRewritingTheWordFromTheDocumentLeavesTheWordInTheShell() throws {
        let harness = try GridInputHarness()
        var editor = LineEditorEcho()
        for word in ["t", "ti", "tie", "tiê", "tiên", "tiêng", "tiếng"] {
            Self.telexKey(harness, word: word)
        }
        harness.view.insertText(" ", replacementRange: Self.none)
        for word in ["V", "Vi", "Vie", "Viê", "Viêt", "Việt"] {
            Self.telexKey(harness, word: word)
        }
        harness.feed(editor.consume(harness.bytes))
        #expect(String(editor.line) == "tiếng Việt")
        #expect(harness.view.attributedString().string == "tiếng Việt")
    }

    /// The answers a text view gives, which Apple's Telex sees before it edits a client (hosted probe, BASICS3 T21).
    @Test func answersLikeATextViewForTheInputMethod() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ti", replacementRange: Self.none)
        #expect(!harness.view.validAttributesForMarkedText().isEmpty)
        #expect(harness.view.characterIndex(for: .zero) == harness.view.selectedRange().location)
        #expect(harness.view.characterIndex(for: .zero) == 2)
    }

    @Test func aKeyThatIsNotTextStartsTheDocumentAgain() throws {
        let harness = try GridInputHarness()
        harness.view.insertText("ls", replacementRange: Self.none)
        harness.view.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(harness.view.attributedString().string.isEmpty)
        #expect(harness.view.selectedRange() == NSRange(location: 0, length: 0))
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
}
