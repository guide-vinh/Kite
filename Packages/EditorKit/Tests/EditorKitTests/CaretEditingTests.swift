@testable import EditorKit
import Foundation
import Testing

/// Pure multi-caret edits: replacements in the old text, carets after the edit.
struct CaretEditingTests {
    /// Applies `edit` to `text` (replacements from the end, as the text view does).
    private func applied(_ edit: CaretEdit, to text: String) -> String {
        let result = NSMutableString(string: text)
        for replacement in edit.replacements.reversed() {
            result.replaceCharacters(in: replacement.range, with: replacement.replacement)
        }
        return result as String
    }

    @Test func typingAtEveryCaretMovesLaterCarets() {
        let text = "ab\ncd\nef"
        let carets = CaretSet([Caret(at: 1), Caret(at: 4), Caret(anchor: 6, head: 8)], primary: 1)
        let edit = CaretEditing.insert("XY", at: carets)
        #expect(applied(edit, to: text) == "aXYb\ncXYd\nXY")
        #expect(edit.carets.carets.map(\.head) == [3, 8, 12])
        let allEmpty = edit.carets.carets.allSatisfy(\.isEmpty)
        #expect(allEmpty)
        #expect(edit.carets.primaryIndex == 1)
    }

    @Test func oneStringPerCaret() {
        let edit = CaretEditing.insert(["1", "22", "333"], at: CaretSet([Caret(at: 0), Caret(at: 2), Caret(at: 4)]))
        #expect(applied(edit, to: "a\nb\nc") == "1a\n22b\n333c")
        #expect(edit.carets.carets.map(\.head) == [1, 5, 10])
    }

    @Test func returnKeepsEachLinesIndentation() {
        let text = "  a\n\tb\nc"
        let carets = CaretSet([Caret(at: 3), Caret(at: 6), Caret(at: 8)])
        let edit = CaretEditing.newline(at: carets, in: text as NSString)
        #expect(applied(edit, to: text) == "  a\n  \n\tb\n\t\nc\n")
        #expect(edit.carets.carets.map(\.head) == [6, 11, 14])
    }

    @Test func tabGoesToEachCaretsNextTabStop() {
        let text = "a\nabc"
        let carets = CaretSet([Caret(at: 1), Caret(at: 5)])
        let spaces = CaretEditing.tab(at: carets, in: text as NSString, tabWidth: 4, usesSpaces: true)
        #expect(applied(spaces, to: text) == "a   \nabc ")
        let tabs = CaretEditing.tab(at: carets, in: text as NSString, tabWidth: 4, usesSpaces: false)
        #expect(applied(tabs, to: text) == "a\t\nabc\t")
    }

    @Test func shiftTabOutdentsEveryCaretLineOnce() throws {
        let text = "    a\n\tb\n  c\nd"
        let carets = CaretSet([Caret(at: 5), Caret(at: 7), Caret(anchor: 10, head: 14)])
        let edit = try #require(CaretEditing.outdent(at: carets, in: text as NSString, tabWidth: 4))
        #expect(applied(edit, to: text) == "a\nb\nc\nd")
        #expect(edit.carets.carets.map(\.head) == [1, 2, 7])
        #expect(edit.carets.carets.last?.anchor == 4)
    }

    @Test func deleteRemovesTheCharacterBeforeEachCaretAndEachSelection() throws {
        let text = "ab\ncd\nef👋"
        let carets = CaretSet([Caret(at: 0), Caret(at: 2), Caret(anchor: 3, head: 5), Caret(at: 10)])
        let edit = try #require(CaretEditing.delete(at: carets, in: text as NSString, forward: false))
        #expect(applied(edit, to: text) == "a\n\nef")
        #expect(edit.carets.carets.map(\.head) == [0, 1, 2, 5])
    }

    @Test func forwardDeleteRemovesTheCharacterAfterEachCaret() throws {
        let text = "ab\ncd"
        let carets = CaretSet([Caret(at: 0), Caret(at: 3), Caret(at: 5)])
        let edit = try #require(CaretEditing.delete(at: carets, in: text as NSString, forward: true))
        #expect(applied(edit, to: text) == "b\nd")
        #expect(edit.carets.carets.map(\.head) == [0, 2, 3])
    }

    @Test func adjacentCaretsDeletingMergeIntoOne() throws {
        let edit = try #require(CaretEditing.delete(
            at: CaretSet([Caret(at: 2), Caret(at: 3)]),
            in: "abcd",
            forward: false
        ))
        #expect(applied(edit, to: "abcd") == "ad")
        #expect(edit.carets.carets == [Caret(at: 1)])
    }

    @Test func nothingToDeleteAtTheEdges() {
        let carets = CaretSet([Caret(at: 0), Caret(at: 0)])
        #expect(CaretEditing.delete(at: carets, in: "ab", forward: false) == nil)
        #expect(CaretEditing.delete(at: CaretSet([Caret(at: 2)]), in: "ab", forward: true) == nil)
    }

    @Test func offsetsMoveThroughReplacements() {
        let replacements = [
            TextReplacement(range: NSRange(location: 2, length: 0), replacement: "xx"),
            TextReplacement(range: NSRange(location: 5, length: 3), replacement: "y"),
        ]
        #expect(CaretEditing.offset(1, through: replacements) == 1)
        #expect(CaretEditing.offset(2, through: replacements) == 4, "after an insertion at the offset")
        #expect(CaretEditing.offset(6, through: replacements) == 8, "inside a replaced range: clamped")
        #expect(CaretEditing.offset(8, through: replacements) == 8)
        #expect(CaretEditing.offset(10, through: replacements) == 10)
    }

    @Test func copyJoinsTheSelectionsWithLineBreaks() {
        let text: NSString = "one two\nthree"
        let carets = CaretSet([Caret(anchor: 0, head: 3), Caret(at: 5), Caret(range: NSRange(location: 8, length: 5))])
        #expect(CaretClipboard.copiedText(of: carets, in: text) == "one\nthree")
        #expect(CaretClipboard.copiedText(of: CaretSet([Caret(at: 1), Caret(at: 4)]), in: text) == nil)
    }

    @Test func pasteGivesOneLinePerCaretOnlyWhenTheCountsMatch() {
        #expect(CaretClipboard.pieces(of: "a\nb\nc", caretCount: 3) == ["a", "b", "c"])
        #expect(CaretClipboard.pieces(of: "a\nb\nc\n", caretCount: 3) == ["a", "b", "c"])
        #expect(CaretClipboard.pieces(of: "a\nb", caretCount: 3) == ["a\nb", "a\nb", "a\nb"])
        #expect(CaretClipboard.pieces(of: "x", caretCount: 2) == ["x", "x"])
    }

    @Test func cutDeletesOnlyTheSelections() throws {
        let carets = CaretSet([Caret(anchor: 0, head: 2), Caret(at: 4), Caret(anchor: 6, head: 8)])
        let edit = try #require(CaretClipboard.cut(carets))
        #expect(applied(edit, to: "abcdefgh") == "cdef")
        #expect(edit.carets.carets.map(\.head) == [0, 2, 4])
        #expect(CaretClipboard.cut(CaretSet([Caret(at: 1), Caret(at: 3)])) == nil)
    }

    @Test func horizontalMotions() {
        let text: NSString = "foo.bar  baz\n👋x"
        #expect(CaretMotion.target(of: .wordRight, from: 0, in: text) == 3)
        #expect(CaretMotion.target(of: .wordRight, from: 3, in: text) == 7)
        #expect(CaretMotion.target(of: .wordLeft, from: 9, in: text) == 4)
        #expect(CaretMotion.target(of: .lineStart, from: 10, in: text) == 0)
        #expect(CaretMotion.target(of: .lineEnd, from: 2, in: text) == 12)
        #expect(CaretMotion.target(of: .right, from: 13, in: text) == 15, "over a surrogate pair")
        #expect(CaretMotion.target(of: .left, from: 15, in: text) == 13)
        let selection = Caret(anchor: 2, head: 6)
        #expect(CaretMotion.left.moved(selection, extending: false, in: text) { o, _ in o } == Caret(at: 2))
        #expect(CaretMotion.right.moved(selection, extending: false, in: text) { o, _ in o } == Caret(at: 6))
        #expect(CaretMotion.right.moved(selection, extending: true, in: text) { o, _ in o } == Caret(
            anchor: 2,
            head: 7
        ))
    }
}
