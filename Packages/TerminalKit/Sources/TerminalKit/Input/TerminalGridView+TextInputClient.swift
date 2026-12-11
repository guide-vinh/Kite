import AppKit
import TerminalCore

/// `NSTextInputClient` for the own terminal view (ADR 0031 D7, TE-IN-01/02/03, TE-REN-10). The terminal cannot edit
/// text in place, so committed text is sent at once, a `replacementRange` ending at the insertion point becomes
/// Backspaces (`TextInputReplacement`), and marked text stays in the view (drawn at the cursor, never sent) until it
/// is committed. Ranges count from a view-local insertion point (`TerminalInputState.insertionOffset`).
extension TerminalGridView: @MainActor NSTextInputClient {
    func insertText(_ string: Any, replacementRange: NSRange) {
        IMEDiag.log("insertText [\(Self.plainText(string))] repl=\(replacementRange) off=\(input.insertionOffset) marked=[\(input.markedText)]")
        let deletions = TextInputReplacement.backspaceCount(
            replacement: replacementRange, selection: selectedRange(), hasMarkedText: hasMarkedText()
        )
        clearMarkedText()
        commit(Self.plainText(string), deletingFirst: deletions)
    }

    override func doCommand(by selector: Selector) {
        IMEDiag.log("doCommand \(selector) off=\(input.insertionOffset) marked=[\(input.markedText)]")
        // A command while composing belongs to the composition; sending it would act ahead of uncommitted text.
        guard !input.hasMarkedText else {
            return
        }
        if let event = input.currentKeyEvent, let key = TerminalKeyEventMapper.keyEvent(from: event) {
            // The real key, so Shift-Tab, Option-Return and keypad Enter keep their modifiers and keypad identity.
            sendKey(key)
        } else if let key = TerminalCommandKeys.keyEvent(for: selector) {
            sendKey(key)
        }
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange _: NSRange) {
        IMEDiag.log("setMarkedText [\(Self.plainText(string))] sel=\(selectedRange) off=\(input.insertionOffset) marked=[\(input.markedText)]")
        let text = Self.plainText(string)
        guard !text.isEmpty else {
            // The input method removed its composition: nothing to commit.
            clearMarkedText()
            return
        }
        input.markedText = text
        input.markedSelection = selectedRange
        invalidateMarkedTextRows()
    }

    /// Accepts the marked text as if inserted (Apple's contract) [design choice, Lead]; nothing when there is none,
    /// so an input method that commits with `insertText` and then calls `unmarkText` sends the text once.
    func unmarkText() {
        IMEDiag.log("unmarkText off=\(input.insertionOffset) marked=[\(input.markedText)]")
        guard input.hasMarkedText else {
            return
        }
        let text = input.markedText
        clearMarkedText()
        commit(text, deletingFirst: 0)
    }

    func selectedRange() -> NSRange {
        IMEDiag.log("selectedRange off=\(input.insertionOffset) marked=[\(input.markedText)]")
        guard input.hasMarkedText else {
            return NSRange(location: input.insertionOffset, length: 0)
        }
        let selection = input.markedSelection
        return NSRange(location: input.insertionOffset + selection.location, length: selection.length)
    }

    func markedRange() -> NSRange {
        IMEDiag.log("markedRange off=\(input.insertionOffset) marked=[\(input.markedText)]")
        guard input.hasMarkedText else {
            return NSRange(location: NSNotFound, length: 0)
        }
        return NSRange(location: input.insertionOffset, length: input.markedText.utf16.count)
    }

    func hasMarkedText() -> Bool {
        IMEDiag.log("hasMarkedText off=\(input.insertionOffset) marked=[\(input.markedText)]")
        return input.hasMarkedText
    }

    func attributedSubstring(forProposedRange range: NSRange, actualRange _: NSRangePointer?) -> NSAttributedString? {
        IMEDiag.log("attributedSubstring \(range) off=\(input.insertionOffset) marked=[\(input.markedText)]")
        return nil
    }

    func validAttributesForMarkedText() -> [NSAttributedString.Key] {
        IMEDiag.log("validAttributes off=\(input.insertionOffset) marked=[\(input.markedText)]")
        return []
    }

    /// The cursor cell, moved right by the marked text's columns before `range`'s start, one cell high, in screen
    /// coordinates (view coordinates without a window): where the candidate window opens.
    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        IMEDiag.log("firstRect \(range) off=\(input.insertionOffset) marked=[\(input.markedText)]")
        actualRange?.pointee = range
        let cell = renderer.cellRect(row: cursor.row, column: cursor.column + markedColumns(before: range.location))
        guard let window else {
            return cell
        }
        return window.convertToScreen(convert(cell, to: nil))
    }

    func characterIndex(for _: NSPoint) -> Int {
        IMEDiag.log("characterIndex off=\(input.insertionOffset) marked=[\(input.markedText)]")
        return NSNotFound
    }
}
