import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The grid view through the `NSAccessibility` methods an assistive app calls (brief T15 Scope 2, spec
/// TE-A11Y-01/02), on a real view fed through its real engine.
@MainActor
struct GridAccessibilityTests {
    private static func host(columns: Int = 20, rows: Int = 5) throws -> RealCycleHost {
        try RealCycleHost(columns: columns, rows: rows)
    }

    private static func localized(_ language: String) throws -> String {
        let path = try #require(TerminalPasteStrings.bundle.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: "terminal.accessibility.label", value: nil, table: "Localizable")
    }

    @Test func isATextAreaLabelledTerminalInBothLanguages() throws {
        let host = try Self.host()
        defer { host.close() }
        #expect(host.view.isAccessibilityElement())
        #expect(host.view.accessibilityRole() == .textArea)
        #expect(host.view.accessibilityLabel() == TerminalAccessibilityStrings.label)
        #expect(try Self.localized("en") == "Terminal")
        #expect(try Self.localized("vi") == "Cửa sổ dòng lệnh")
        #expect(try [Self.localized("en"), Self.localized("vi")].contains(host.view.accessibilityLabel() ?? ""))
    }

    @Test func valueIsTheVisibleText() throws {
        let host = try Self.host()
        defer { host.close() }
        host.feed("hello  \r\n  wo中rld")
        let value = try #require(host.view.accessibilityValue() as? String)
        #expect(value == "hello\n  wo中rld\n\n\n")
        #expect(host.view.accessibilityNumberOfCharacters() == value.utf16.count)
        #expect(host.view.accessibilityVisibleCharacterRange() == NSRange(location: 0, length: value.utf16.count))
        #expect(host.view.accessibilityLine(for: 8) == 1)
        #expect(host.view.accessibilityRange(forLine: 1) == NSRange(location: 6, length: 9))
        #expect(host.view.accessibilityString(for: NSRange(location: 8, length: 3)) == "wo中")
        #expect(host.view.accessibilityAttributedString(for: NSRange(location: 0, length: 5))?.string == "hello")
        #expect(host.view.accessibilityRange(forLine: 9).location == NSNotFound)
    }

    @Test func scrolledUpTheValueIsTheViewportText() throws {
        let host = try Self.host(rows: 3)
        defer { host.close() }
        host.feed((0 ..< 6).map { "line \($0)" }.joined(separator: "\r\n"))
        #expect(host.view.accessibilityValue() as? String == "line 3\nline 4\nline 5")
        host.view.scrollViewport(by: 2)
        #expect(host.view.accessibilityValue() as? String == "line 1\nline 2\nline 3")
        #expect(
            host.view.accessibilitySelectedTextRange().location == host.view.accessibilityNumberOfCharacters(),
            "the cursor is below the scrolled-up view"
        )
        host.view.scrollViewportToBottom()
        #expect(host.view.accessibilityValue() as? String == "line 3\nline 4\nline 5")
    }

    @Test func insertionPointFollowsTheCursor() throws {
        let host = try Self.host()
        defer { host.close() }
        host.feed("a\r\nbb\r\nccc")
        #expect(host.view.accessibilityInsertionPointLineNumber() == 2)
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: 8, length: 0))
        #expect(host.view.accessibilitySelectedText() == "")
        host.feed("\u{1B}[2;2H")
        #expect(host.view.accessibilityInsertionPointLineNumber() == 1)
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: 3, length: 0))
        host.feed("\u{1B}[2;9H")
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: 4, length: 0), "clamped to the text")
        host.feed("\u{1B}[?25l")
        let end = host.view.accessibilityNumberOfCharacters()
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: end, length: 0), "hidden: the end")
    }

    @Test func selectedTextIsTheSelection() throws {
        let host = try Self.host()
        defer { host.close() }
        host.feed("hello world\r\nsecond line")
        let reader = host.engine.reader()
        let top = host.view.viewport.topLine
        var selection = TerminalSelection.begin(
            at: TerminalTextPosition(line: top, column: 6), granularity: .character, in: reader
        )
        selection.extend(to: TerminalTextPosition(line: top, column: 11), in: reader)
        host.view.setSelection(selection)
        #expect(host.view.accessibilitySelectedText() == "world")
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: 6, length: 5))
        selection.extend(to: TerminalTextPosition(line: top + 1, column: 6), in: reader)
        host.view.setSelection(selection)
        let copied = TerminalSelectionText.text(of: selection, in: reader)
        #expect(copied == "world\nsecond")
        #expect(host.view.accessibilitySelectedText() == copied)
        #expect(host.view.accessibilitySelectedTextRange() == NSRange(location: 6, length: 12))
    }

    /// The text is built when asked, not per frame, and dropped when the drawing changes.
    @Test func theTextIsBuiltOnlyWhenAsked() throws {
        let host = try Self.host()
        defer { host.close() }
        host.feed("one")
        #expect(host.view.accessibility.text == nil)
        _ = host.view.accessibilityValue()
        #expect(host.view.accessibility.text != nil)
        host.feed(" two")
        #expect(host.view.accessibility.text == nil)
        #expect(host.view.accessibilityValue() as? String == "one two\n\n\n\n")
    }
}
