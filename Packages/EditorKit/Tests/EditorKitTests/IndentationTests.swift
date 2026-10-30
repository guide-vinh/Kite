@testable import EditorKit
import Foundation
import Testing

struct IndentationTests {
    @Test func detectsTabsWhenMostIndentedLinesStartWithATab() {
        #expect(IndentationDetector.usesTabs(in: "func a() {\n\tx\n\ty\n  z\n}"))
    }

    @Test func detectsSpacesWhenMostIndentedLinesStartWithASpace() {
        #expect(!IndentationDetector.usesTabs(in: "func a() {\n    x\n    y\n\tz\n}"))
    }

    @Test func unindentedDocumentUsesSpaces() {
        #expect(!IndentationDetector.usesTabs(in: "a\nb\n"))
        #expect(!IndentationDetector.usesTabs(in: ""))
    }

    @Test func detectionSamplesOnlyTheFirstLines() {
        let text = "  a\n" + String(repeating: "\tb\n", count: 5)
        #expect(!IndentationDetector.usesTabs(in: text as NSString, sampleLines: 1))
        #expect(IndentationDetector.usesTabs(in: text as NSString, sampleLines: 6))
    }

    @Test func leadingWhitespaceStopsAtTheFirstOtherCharacter() {
        #expect(LineIndenter.leadingWhitespace(of: "\t  let x") == "\t  ")
        #expect(LineIndenter.leadingWhitespace(of: "x  ") == "")
    }

    @Test func columnExpandsTabsToTabStops() {
        #expect(LineIndenter.column(after: "ab", tabWidth: 4) == 2)
        #expect(LineIndenter.column(after: "ab\t", tabWidth: 4) == 4)
        #expect(LineIndenter.column(after: "\t\tx", tabWidth: 4) == 9)
    }

    @Test func tabInsertsSpacesToTheNextStop() {
        #expect(LineIndenter.tabInsertion(atColumn: 0, tabWidth: 4, usesSpaces: true) == "    ")
        #expect(LineIndenter.tabInsertion(atColumn: 6, tabWidth: 4, usesSpaces: true) == "  ")
        #expect(LineIndenter.tabInsertion(atColumn: 6, tabWidth: 4, usesSpaces: false) == "\t")
    }

    @Test func indentSkipsEmptyLines() {
        #expect(LineIndenter.indent("a\n\nb\n", unit: "  ") == "  a\n\n  b\n")
    }

    @Test func outdentRemovesOneLevel() {
        #expect(LineIndenter.outdent("\ta\n      b\n  c\nd", tabWidth: 4) == "a\n  b\nc\nd")
    }

    @Test func indentKeepsCarriageReturnsOfMixedEndings() {
        #expect(LineIndenter.indent("a\r\nb", unit: "\t") == "\ta\r\n\tb")
    }
}
