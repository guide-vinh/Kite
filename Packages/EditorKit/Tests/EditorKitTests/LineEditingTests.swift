@testable import EditorKit
import Foundation
import Testing

/// The pure line actions (`LineEditing`): the text after the edit and the selection, on empty text, a last line
/// without a line break, CRLF files, multi-line selections and non-ASCII text.
struct LineEditingTests {
    /// Applies `edit` to `text`.
    private func applied(_ edit: LineEdit?, to text: String) throws -> String {
        let edit = try #require(edit)
        return (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
    }

    private func range(_ location: Int, _ length: Int = 0) -> NSRange {
        NSRange(location: location, length: length)
    }

    // MARK: Line blocks

    @Test func blockOfASelectionEndingAfterALineBreakExcludesTheNextLine() {
        let text = "a\nb\nc" as NSString
        #expect(LineBlock(touching: range(0, 2), in: text).lines == ["a"])
        #expect(LineBlock(touching: range(0, 3), in: text).lines == ["a", "b"])
        #expect(LineBlock(touching: range(4), in: text).lines == ["c"])
        #expect(!LineBlock(touching: range(4), in: text).endsWithBreak)
    }

    @Test func crlfFilesSplitAndJoinWithCRLF() {
        let text = "a\r\nb\r\n" as NSString
        let block = LineBlock(touching: range(0, text.length), in: text)
        #expect(block.lineBreak == "\r\n")
        #expect(block.lines == ["a", "b"])
        #expect(block.joined(block.lines, trailingBreak: true) == "a\r\nb\r\n")
        #expect(LineBlock.lineBreak(of: "a\nb\r\n") == "\n", "the first break decides")
    }

    // MARK: Duplicate

    @Test func duplicateCopiesTheCaretLineBelowAndMovesTheCaretIntoTheCopy() throws {
        let edit = LineEditing.duplicate(in: "ab\ncd\n", selection: range(1))
        #expect(try applied(edit, to: "ab\ncd\n") == "ab\nab\ncd\n")
        #expect(edit.selection == range(4))
    }

    @Test func duplicateOfTheLastLineWithoutBreakAddsOne() throws {
        #expect(try applied(LineEditing.duplicate(in: "ab\ncd", selection: range(4)), to: "ab\ncd") == "ab\ncd\ncd")
        let crlf = "ab\r\ncd"
        #expect(try applied(LineEditing.duplicate(in: crlf as NSString, selection: range(5)), to: crlf) ==
            "ab\r\ncd\r\ncd")
    }

    @Test func duplicateOfEmptyTextAddsAnEmptyLine() throws {
        let edit = LineEditing.duplicate(in: "", selection: range(0))
        #expect(try applied(edit, to: "") == "\n")
        #expect(edit.selection == range(1))
    }

    @Test func duplicateOfASelectionInsertsItAfterItselfAndSelectsTheCopy() throws {
        let text = "let é = 1\nnext"
        let selection = range(4, 1) // "é"
        let edit = LineEditing.duplicate(in: text as NSString, selection: selection)
        #expect(try applied(edit, to: text) == "let éé = 1\nnext")
        #expect(edit.selection == range(5, 1))
        let multiLine = LineEditing.duplicate(in: "a\nb\n", selection: range(0, 4))
        #expect(try applied(multiLine, to: "a\nb\n") == "a\nb\na\nb\n")
    }

    // MARK: Delete Line

    @Test func deleteRemovesTheTouchedLinesWithTheirBreak() throws {
        let text = "one\ntwo\nthree\n"
        let edit = LineEditing.deleteLines(in: text as NSString, selection: range(1, 5)) // "ne\ntw"
        #expect(try applied(edit, to: text) == "three\n")
        #expect(edit?.selection == range(0))
    }

    @Test func deleteOfTheLastLineTakesTheBreakBeforeIt() throws {
        let edit = LineEditing.deleteLines(in: "one\ntwo", selection: range(5))
        #expect(try applied(edit, to: "one\ntwo") == "one")
        #expect(edit?.selection == range(0))
        #expect(try applied(LineEditing.deleteLines(in: "one\r\ntwo", selection: range(6)), to: "one\r\ntwo") == "one")
        #expect(try applied(LineEditing.deleteLines(in: "only", selection: range(2)), to: "only").isEmpty)
    }

    @Test func deleteInEmptyTextDoesNothing() {
        #expect(LineEditing.deleteLines(in: "", selection: range(0)) == nil)
    }

    // MARK: Move Line Up / Down

    @Test func moveUpSwapsWithTheLineAboveAndTheSelectionFollows() throws {
        let text = "a\nbé\nc\n"
        let edit = LineEditing.moveUp(in: text as NSString, selection: range(3, 1)) // "é"
        #expect(try applied(edit, to: text) == "bé\na\nc\n")
        #expect(edit?.selection == range(1, 1))
    }

    @Test func moveUpOfTheLastLineWithoutBreak() throws {
        let edit = LineEditing.moveUp(in: "a\nb", selection: range(2))
        #expect(try applied(edit, to: "a\nb") == "b\na")
        #expect(edit?.selection == range(0))
        #expect(try applied(LineEditing.moveUp(in: "a\r\nb", selection: range(3)), to: "a\r\nb") == "b\r\na")
    }

    @Test func moveDownSwapsWithTheLineBelowAndTheSelectionFollows() throws {
        let text = "a\nb\nc"
        let edit = LineEditing.moveDown(in: text as NSString, selection: range(0, 4)) // "a\nb\n": two lines
        #expect(try applied(edit, to: text) == "c\na\nb")
        #expect(edit?.selection == range(2, 4))
        let crlf = "a\r\nb\r\n"
        #expect(try applied(LineEditing.moveDown(in: crlf as NSString, selection: range(0)), to: crlf) == "b\r\na\r\n")
    }

    @Test func moveIsANoOpAtTheEdges() {
        #expect(LineEditing.moveUp(in: "a\nb", selection: range(0)) == nil)
        #expect(LineEditing.moveDown(in: "a\nb", selection: range(2)) == nil)
        #expect(LineEditing.moveDown(in: "a\nb\n", selection: range(2)) == nil, "the empty end line is not a line")
        #expect(LineEditing.moveUp(in: "a\nb\n", selection: range(4)) == nil, "the empty end line does not move")
        #expect(LineEditing.moveUp(in: "", selection: range(0)) == nil)
        #expect(LineEditing.moveDown(in: "", selection: range(0)) == nil)
    }

    // MARK: Toggle Line Comment

    @Test func commentInsertsTheMarkerAtTheSmallestIndentation() throws {
        let text = "    a\n\n  b\n"
        let edit = LineEditing.toggleComment(in: text as NSString, selection: range(0, text.utf16.count), prefix: "//")
        #expect(try applied(edit, to: text) == "  //   a\n\n  // b\n", "the blank line is left alone")
        #expect(edit?.selection == range(0, 17), "the selection covers the commented lines")
    }

    @Test func uncommentWhenEveryNonBlankLineIsCommented() throws {
        let text = "  // a\n\n  //b\n"
        let edit = LineEditing.toggleComment(in: text as NSString, selection: range(3, 6), prefix: "//")
        #expect(try applied(edit, to: text) == "  a\n\n  b\n")
    }

    @Test func aMixOfCommentedAndPlainLinesIsCommented() throws {
        let text = "# a\nb"
        let edit = LineEditing.toggleComment(in: text as NSString, selection: range(0, 5), prefix: "#")
        #expect(try applied(edit, to: text) == "# # a\n# b")
    }

    @Test func commentKeepsTheCaretOnItsText() throws {
        let text = "x = 1\ny"
        let edit = LineEditing.toggleComment(in: text as NSString, selection: range(2), prefix: "#")
        #expect(try applied(edit, to: text) == "# x = 1\ny")
        #expect(edit?.selection == range(4))
        let back = LineEditing.toggleComment(in: "# x = 1\ny", selection: range(4), prefix: "#")
        #expect(back?.selection == range(2))
    }

    @Test func commentHandlesCRLFAndUnicode() throws {
        let text = "😀 = 1\r\nb\r\n"
        let edit = LineEditing.toggleComment(in: text as NSString, selection: range(0, 9), prefix: "//")
        #expect(try applied(edit, to: text) == "// 😀 = 1\r\n// b\r\n")
    }

    @Test func commentOfBlankLinesOrEmptyTextDoesNothing() {
        #expect(LineEditing.toggleComment(in: "", selection: range(0), prefix: "//") == nil)
        #expect(LineEditing.toggleComment(in: "  \n", selection: range(0), prefix: "//") == nil)
    }

    @Test func lineCommentPrefixes() {
        #expect(SyntaxLanguage.swift.lineCommentPrefix == "//")
        #expect(SyntaxLanguage.javaScript.lineCommentPrefix == "//")
        #expect(SyntaxLanguage.typeScript.lineCommentPrefix == "//")
        #expect(SyntaxLanguage.python.lineCommentPrefix == "#")
        #expect(SyntaxLanguage.shell.lineCommentPrefix == "#")
        #expect(SyntaxLanguage.yaml.lineCommentPrefix == "#")
        #expect(SyntaxLanguage.json.lineCommentPrefix == nil)
        #expect(SyntaxLanguage.markdown.lineCommentPrefix == nil)
        #expect(SyntaxLanguage.plainText.lineCommentPrefix == nil)
    }
}
