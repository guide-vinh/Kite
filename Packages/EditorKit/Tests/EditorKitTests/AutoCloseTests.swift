import AppKit
@testable import EditorKit
import Testing

@MainActor
struct AutoCloseTests {
    private func harness(
        _ text: String = "",
        language: SyntaxLanguage = .swift,
        autoCloses: Bool = true
    ) -> EditorHarness {
        var configuration = TestPalette.configuration(language: language)
        configuration.autoClosesBrackets = autoCloses
        let harness = EditorHarness(text: text, configuration: configuration)
        harness.textView.setSelectedRange(NSRange(location: (text as NSString).length, length: 0))
        harness.highlight()
        return harness
    }

    @Test(arguments: [("(", "()"), ("[", "[]"), ("{", "{}"), ("\"", "\"\"")])
    func eachOpenerInsertsItsCloserAfterTheCaret(opener: String, expected: String) {
        let harness = harness("x = ")
        defer { harness.close() }
        harness.type(opener)
        #expect(harness.buffer.text == "x = " + expected)
        #expect(harness.textView.selectedRange() == NSRange(location: 5, length: 0))
    }

    @Test func quotesFollowTheLanguage() {
        let swift = harness("", language: .swift)
        defer { swift.close() }
        swift.type("'")
        #expect(swift.buffer.text == "'")
        let script = harness("", language: .javaScript)
        defer { script.close() }
        script.type("'")
        script.type("`")
        #expect(script.buffer.text == "'`'")
        let prose = harness("", language: .markdown)
        defer { prose.close() }
        prose.type("'")
        prose.type("`")
        #expect(prose.buffer.text == "'``")
        let plain = harness("", language: .plainText)
        defer { plain.close() }
        plain.type("'")
        #expect(plain.buffer.text == "'")
    }

    @Test func aQuoteAfterAWordCharacterIsNotPaired() {
        let harness = harness("don", language: .python)
        defer { harness.close() }
        harness.type("'")
        #expect(harness.buffer.text == "don'")
    }

    @Test func anOpenerBeforeAWordIsNotClosed() {
        let harness = harness("value")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.type("(")
        #expect(harness.buffer.text == "(value")
    }

    @Test func typingTheCloserTypesOverTheAutoInsertedOne() {
        let harness = harness("f")
        defer { harness.close() }
        harness.type("(")
        harness.type("a")
        harness.type(")")
        #expect(harness.buffer.text == "f(a)")
        #expect(harness.textView.selectedRange() == NSRange(location: 4, length: 0))
        harness.type("\"")
        harness.type("\"")
        #expect(harness.buffer.text == "f(a)\"\"")
        #expect(harness.textView.selectedRange() == NSRange(location: 6, length: 0))
    }

    @Test func aCloserTheUserTypedIsNotTypedOver() {
        let harness = harness("f()")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        harness.type(")")
        #expect(harness.buffer.text == "f())")
    }

    @Test func backspaceBetweenAnEmptyAutoInsertedPairDeletesBoth() {
        let harness = harness("x")
        defer { harness.close() }
        harness.type("[")
        harness.textView.deleteBackward(nil)
        #expect(harness.buffer.text == "x")
        #expect(harness.textView.selectedRange() == NSRange(location: 1, length: 0))
    }

    @Test func backspaceBetweenAPairTheUserTypedDeletesOneCharacter() {
        let harness = harness("x[]")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 2, length: 0))
        harness.textView.deleteBackward(nil)
        #expect(harness.buffer.text == "x]")
    }

    @Test func anOpenerWrapsTheSelectionAndKeepsItSelected() {
        let harness = harness("let a = value")
        defer { harness.close() }
        harness.textView.setSelectedRange(NSRange(location: 8, length: 5))
        harness.type("(")
        #expect(harness.buffer.text == "let a = (value)")
        #expect(harness.textView.selectedRange() == NSRange(location: 9, length: 5))
        harness.type("\"")
        #expect(harness.buffer.text == "let a = (\"value\")")
    }

    @Test func nothingIsClosedInsideAStringOrAComment() {
        let string = harness("let s = \"a ")
        defer { string.close() }
        string.type("(")
        #expect(string.buffer.text == "let s = \"a (")
        let comment = harness("// see ")
        defer { comment.close() }
        comment.type("{")
        comment.type("\"")
        #expect(comment.buffer.text == "// see {\"")
    }

    @Test func afterAClosedStringBracketsCloseAgain() {
        let harness = harness("let s = \"a\" + ")
        defer { harness.close() }
        harness.type("(")
        #expect(harness.buffer.text == "let s = \"a\" + ()")
    }

    @Test func offBySettingTypesVerbatim() {
        let harness = harness("x = ", autoCloses: false)
        defer { harness.close() }
        harness.type("(")
        harness.type("\"")
        #expect(harness.buffer.text == "x = (\"")
    }

    @Test func eachInsertionIsOneUndoStep() {
        let harness = harness("")
        defer { harness.close() }
        harness.type("(")
        harness.finishEvent()
        #expect(harness.buffer.text == "()")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == "")
        #expect(!harness.buffer.undoManager.canUndo)
    }

    @Test func aReadOnlyEditorInsertsNothing() {
        var configuration = TestPalette.configuration(isEditable: false)
        configuration.autoClosesBrackets = true
        let harness = EditorHarness(text: "x", configuration: configuration)
        defer { harness.close() }
        harness.type("(")
        #expect(harness.buffer.text == "x")
    }

    @Test func theRoleIsAskedOnlyForACharacterThatWouldBePaired() {
        let harness = harness("f")
        defer { harness.close() }
        var asked = 0
        harness.textView.roleAtInsertion = { _ in
            asked += 1
            return nil
        }
        harness.type("a")
        harness.type(" ")
        harness.type(")")
        #expect(asked == 0)
        harness.type("(")
        #expect(asked == 1)
        harness.type(")")
        #expect(asked == 1)
        #expect(harness.buffer.text == "fa )()")
    }

    @Test func attributedTextIsAutoClosedAndTypedOverLikeAString() {
        let harness = harness("x = ")
        defer { harness.close() }
        harness.textView.insertText(NSAttributedString(string: "("), replacementRange: harness.textView.selectedRange())
        #expect(harness.buffer.text == "x = ()")
        harness.textView.insertText(NSAttributedString(string: ")"), replacementRange: harness.textView.selectedRange())
        #expect(harness.buffer.text == "x = ()")
        #expect(harness.textView.selectedRange() == NSRange(location: 6, length: 0))
    }
}
