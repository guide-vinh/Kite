@testable import Kite
import Testing

/// Search Everywhere's field text (pure): `>` switches to Actions and is consumed; `name:N` / `name:N:C` split off the
/// line; colons that do not start a line stay in the name.
struct SearchEverywhereQueryTests {
    @Test func plainTextIsTheQuery() {
        let query = SearchEverywhereQuery("view model")
        #expect(query.text == "view model")
        #expect(query.line == nil)
        #expect(!query.switchesToActions)
    }

    @Test func leadingGreaterThanSwitchesToActionsAndIsConsumed() {
        let query = SearchEverywhereQuery(">find")
        #expect(query.switchesToActions)
        #expect(query.text == "find")
        #expect(query.line == nil)
        #expect(SearchEverywhereQuery(">").text.isEmpty)
        #expect(!SearchEverywhereQuery("a>b").switchesToActions)
    }

    @Test func nameColonLineGoesToThatLine() {
        let query = SearchEverywhereQuery("Workspace.swift:42")
        #expect(query.text == "Workspace.swift")
        #expect(query.line == LineColumnQuery(line: 42, column: 1))
    }

    @Test func nameColonLineColonColumn() {
        let query = SearchEverywhereQuery("main:7:3")
        #expect(query.text == "main")
        #expect(query.line == LineColumnQuery(line: 7, column: 3))
    }

    @Test(arguments: ["main:", "main:x", "main:0", "main:7:", "main:-1", "main:7:x"])
    func aSuffixThatIsNotALineStaysInTheName(text: String) {
        let query = SearchEverywhereQuery(text)
        #expect(query.text == text)
        #expect(query.line == nil)
    }

    @Test func colonsBeforeTheLineStayInTheName() {
        let query = SearchEverywhereQuery("a:b:12")
        #expect(query.text == "a:b")
        #expect(query.line == LineColumnQuery(line: 12, column: 1))
    }
}
