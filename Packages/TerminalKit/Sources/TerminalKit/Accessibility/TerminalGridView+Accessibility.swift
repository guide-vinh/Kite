import AppKit
import TerminalCore

/// The own terminal view as a text area for assistive apps (brief T15, ADR 0031 D8, spec TE-A11Y-01/02): labelled
/// "Terminal", its value the visible text (`TerminalAccessibilityText`), the cursor as the insertion point and the
/// selection's visible part as the selected range. Full scrollback navigation is later (D8). Content is never logged.
extension TerminalGridView {
    /// The text of what the view draws now: built on the first query after the drawing changed, then reused.
    var accessibilityText: TerminalAccessibilityText {
        if let text = accessibility.text {
            return text
        }
        let text = TerminalAccessibilityText(rows: drawnRows.map(\.row), cursor: accessibilityCursor)
        accessibility.text = text
        return text
    }

    /// The cursor in view rows, or nil when the program hides it (DECTCEM) or it is below a scrolled-up view. The
    /// blink phase does not count: a blinking cursor stays the insertion point.
    var accessibilityCursor: TerminalCursorPosition? {
        guard blink.isCursorVisible, let row = drawnRow(ofScreenRow: cursor.row) else {
            return nil
        }
        return TerminalCursorPosition(row: row, column: cursor.column)
    }

    /// The visible part of the selection as a text range, or nil when nothing selected is in view.
    var accessibilitySelectionRange: Range<Int>? {
        guard let selection, !selection.isEmpty else {
            return nil
        }
        let text = accessibilityText
        var lower: Int?
        var upper = 0
        for row in text.lines.indices {
            guard let columns = selection.columns(onLine: viewport.topLine + row) else {
                continue
            }
            let line = text.lines[row]
            lower = lower ?? line.index(ofColumn: columns.lowerBound)
            upper = line.boundaryIndex(beforeColumn: columns.upperBound)
        }
        return lower.map { $0 ..< max($0, upper) }
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .textArea
    }

    override func accessibilityLabel() -> String? {
        TerminalAccessibilityStrings.label
    }

    override func accessibilityValue() -> Any? {
        accessibilityText.string
    }

    override func accessibilityNumberOfCharacters() -> Int {
        accessibilityText.length
    }

    override func accessibilityVisibleCharacterRange() -> NSRange {
        NSRange(location: 0, length: accessibilityText.length)
    }

    override func accessibilityInsertionPointLineNumber() -> Int {
        let text = accessibilityText
        return text.line(forCharacterIndex: text.insertionPoint ?? text.length)
    }

    /// The selection's visible part; else the cursor as an empty range (the end of the text when it is hidden).
    ///
    /// A range in the value (`accessibilityValue()`), not in `accessibilitySelectedText()`: they differ at a soft
    /// wrap, where the value has a `\n` between the rows and the selected text (what Copy gives) joins them. So
    /// across each soft wrap the range is one longer than the selected text (more when Copy also keeps blanks at the
    /// end of the wrapped row that the value drops).
    override func accessibilitySelectedTextRange() -> NSRange {
        let text = accessibilityText
        let range = accessibilitySelectionRange ?? {
            let point = text.insertionPoint ?? text.length
            return point ..< point
        }()
        return NSRange(location: range.lowerBound, length: range.count)
    }

    /// Exactly what Copy puts on the pasteboard (`copiedText(of:lines:)`) for the selection's part on the visible
    /// rows: soft wraps joined, trailing blanks as Copy trims them; `""` when nothing selected is in view.
    override func accessibilitySelectedText() -> String? {
        guard let selection, accessibilitySelectionRange != nil else {
            return ""
        }
        let top = viewport.topLine
        return copiedText(of: selection, lines: top ..< top + accessibilityText.lines.count)
    }

    override func accessibilityLine(for index: Int) -> Int {
        accessibilityText.line(forCharacterIndex: index)
    }

    override func accessibilityRange(forLine line: Int) -> NSRange {
        guard let range = accessibilityText.range(forLine: line) else {
            return NSRange(location: NSNotFound, length: 0)
        }
        return NSRange(location: range.lowerBound, length: range.count)
    }

    override func accessibilityString(for range: NSRange) -> String? {
        TerminalAccessibilityRange.range(range).flatMap { accessibilityText.substring($0) }
    }

    override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        accessibilityString(for: range).map { NSAttributedString(string: $0) }
    }
}
