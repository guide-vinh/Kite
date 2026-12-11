import AppKit
import TerminalCore

/// Helpers behind the `NSTextInputClient` methods: committing text, clearing and drawing marked text.
extension TerminalGridView {
    /// The marked text to draw at the cursor, or nil when there is none (TE-REN-10).
    var markedTextDrawState: TerminalMarkedTextDrawState? {
        guard input.hasMarkedText else {
            return nil
        }
        return TerminalMarkedTextDrawState(text: input.markedText, position: cursor)
    }

    /// Sends `deletions` Backspaces, then `text` as typed text (no normalisation; empty text sends nothing), and
    /// moves the insertion point past it.
    func commit(_ text: String, deletingFirst deletions: Int) {
        for _ in 0 ..< deletions {
            sendKey(KeyEvent(key: .backspace))
        }
        guard let first = text.first else {
            return
        }
        send(KeyEncoder.encode(KeyEvent(key: .character(first), text: text), options: keyEncodingOptions()))
        input.insertionOffset += text.utf16.count
    }

    /// Drops the marked text without sending it.
    func clearMarkedText() {
        guard input.hasMarkedText else {
            return
        }
        input.markedText = ""
        input.markedSelection = NSRange(location: 0, length: 0)
        invalidateMarkedTextRows()
    }

    /// The cursor row and its neighbours (marked diacritics may overflow the row), where they are drawn (T11).
    func invalidateMarkedTextRows() {
        guard let row = drawnRow(ofScreenRow: cursor.row) else {
            return
        }
        let neighbours = TerminalRenderLayout.neighbourRows
        invalidate(rowRects(IndexSet(integersIn: max(0, row - neighbours) ... row + neighbours)))
    }

    /// The display columns of the marked text before the UTF-16 location `location` (counted like `markedRange`).
    func markedColumns(before location: Int) -> Int {
        guard input.hasMarkedText, location != NSNotFound else {
            return 0
        }
        let marked = input.markedText as NSString
        let units = min(max(location - input.insertionOffset, 0), marked.length)
        return TerminalTextColumns.columns(of: marked.substring(to: units))
    }

    /// The plain string of an `NSTextInputClient` argument (`String`/`NSString` or `NSAttributedString`).
    static func plainText(_ string: Any) -> String {
        if let attributed = string as? NSAttributedString {
            return attributed.string
        }
        return string as? String ?? ""
    }
}
