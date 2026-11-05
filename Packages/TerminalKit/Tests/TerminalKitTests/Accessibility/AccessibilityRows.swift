import TerminalCore
@testable import TerminalKit

/// Screen rows made by the real emulator from fed text (brief T15 tests), for the pure accessibility adapter.
enum AccessibilityRows {
    /// The screen rows after feeding `text` (UTF-8) to a new engine of `columns` × `rows`.
    static func rows(_ text: String, columns: Int = 20, rows: Int = 4) -> [TerminalRow] {
        let engine = TerminalEngine(columns: columns, rows: rows)
        engine.feed(Array(text.utf8))
        let reader = engine.reader()
        return (0 ..< rows).compactMap { reader.displayRow(reader.screenFirstLine + $0)?.row }
    }

    /// The accessibility text of the screen after feeding `text`.
    static func text(
        _ text: String, columns: Int = 20, rows: Int = 4, cursor: TerminalCursorPosition? = nil
    ) -> TerminalAccessibilityText {
        TerminalAccessibilityText(rows: Self.rows(text, columns: columns, rows: rows), cursor: cursor)
    }
}
