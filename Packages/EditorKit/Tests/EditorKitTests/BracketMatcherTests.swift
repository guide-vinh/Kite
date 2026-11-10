@testable import EditorKit
import Foundation
import Testing

struct BracketMatcherTests {
    private func pair(
        _ text: String,
        caret: Int,
        limit: Int = 1000,
        isCode: (Int) -> Bool = { _ in true }
    ) -> BracketPair? {
        BracketMatcher.pair(in: text as NSString, caret: caret, limit: limit, isCode: isCode)
    }

    @Test(arguments: ["(x)", "[x]", "{x}"])
    func eachKindMatchesFromTheOpenerAndFromTheCloser(text: String) {
        #expect(pair(text, caret: 0) == BracketPair(open: 0, close: 2))
        #expect(pair(text, caret: 1) == BracketPair(open: 0, close: 2))
        #expect(pair(text, caret: 3) == BracketPair(open: 0, close: 2))
    }

    @Test func theBracketBeforeTheCaretWins() {
        // Caret between ")" and "(": the ")" before it is matched, not the "(" after it.
        #expect(pair("(a)(b)", caret: 3) == BracketPair(open: 0, close: 2))
    }

    @Test func nestingIsCountedPerKind() {
        let text = "f(a(b)[c{d}], e)"
        #expect(pair(text, caret: 1) == BracketPair(open: 1, close: 15))
        #expect(pair(text, caret: 4) == BracketPair(open: 3, close: 5))
        #expect(pair(text, caret: 7) == BracketPair(open: 6, close: 11))
        #expect(pair(text, caret: 9) == BracketPair(open: 8, close: 10))
    }

    @Test func otherKindsDoNotCount() {
        #expect(pair("(]x)", caret: 0) == BracketPair(open: 0, close: 3))
    }

    @Test func unbalancedBracketsHaveNoPair() {
        #expect(pair("(a(b)", caret: 0) == nil)
        #expect(pair("a)", caret: 2) == nil)
        #expect(pair("x", caret: 0) == nil)
        #expect(pair("", caret: 0) == nil)
    }

    @Test func caretAwayFromABracketHasNoPair() {
        #expect(pair("(ab)", caret: 2) == nil)
    }

    @Test func bracketsOutsideCodeAreSkipped() {
        // "(" ")" ")": the middle ")" is in a string (offset 3), so the opener pairs with the last one.
        let text = "( \")\" )"
        let inString: Set = [2, 3, 4]
        #expect(pair(text, caret: 0, isCode: { !inString.contains($0) }) == BracketPair(open: 0, close: 6))
        // A caret next to a bracket inside a string matches nothing.
        #expect(pair(text, caret: 4, isCode: { !inString.contains($0) }) == nil)
    }

    @Test func aPairFartherThanTheLimitIsNotFound() {
        let text = "(" + String(repeating: "x", count: 10) + ")"
        #expect(pair(text, caret: 0, limit: 11) == BracketPair(open: 0, close: 11))
        #expect(pair(text, caret: 0, limit: 10) == nil)
        #expect(pair(text, caret: 12, limit: 10) == nil)
        #expect(pair(text, caret: 12, limit: 11) == BracketPair(open: 0, close: 11))
    }

    @Test func nonASCIITextKeepsUTF16Offsets() {
        let text = "(🪁é)"
        #expect(pair(text, caret: 0) == BracketPair(open: 0, close: 4))
    }
}
