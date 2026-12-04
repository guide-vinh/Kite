import AppKit

/// Copy, Cut and Paste with one selection: AppKit's own on the general pasteboard; on a named pasteboard
/// (`caretPasteboard`, from `EditorConfiguration.pasteboardName`) the selection's plain text is written there and
/// pasted from there, so the general pasteboard is never read or written.
extension EditorTextView {
    private var usesGeneralPasteboard: Bool {
        caretPasteboard.name == NSPasteboard.general.name
    }

    func copySelection(_ sender: Any?) {
        guard !usesGeneralPasteboard else {
            return super.copy(sender)
        }
        writeSelectedText()
    }

    /// The selection's plain text on `caretPasteboard`; `false` when nothing is selected.
    @discardableResult
    private func writeSelectedText() -> Bool {
        let range = selectedRange()
        guard range.length > 0, let text = textStorage?.mutableString.substring(with: range) else {
            return false
        }
        caretPasteboard.clearContents()
        caretPasteboard.setString(text, forType: .string)
        return true
    }

    func cutSelection(_ sender: Any?) {
        guard !usesGeneralPasteboard else {
            return super.cut(sender)
        }
        guard isEditable, writeSelectedText() else {
            return
        }
        delete(sender)
    }

    /// Whether Paste / Paste as Plain Text is enabled on a named pasteboard: editable and text on that pasteboard.
    /// AppKit's own validation reads the general pasteboard, which this view never pastes from then; `nil` for any
    /// other action, or on the general pasteboard (AppKit decides).
    func namedPasteboardValidation(of action: Selector?) -> Bool? {
        guard !usesGeneralPasteboard,
              action == #selector(paste(_:)) || action == #selector(pasteAsPlainText(_:))
        else {
            return nil
        }
        return isEditable && caretPasteboard.string(forType: .string) != nil
    }

    func pasteSelection(_ sender: Any?, plain: Bool = false) {
        guard !usesGeneralPasteboard else {
            return plain ? super.pasteAsPlainText(sender) : super.paste(sender)
        }
        guard isEditable, let text = caretPasteboard.string(forType: .string) else {
            return
        }
        // As AppKit's paste: no typing aids (auto-close, indentation), one undo step, caret after the text.
        let range = selectedRange()
        guard shouldChangeText(in: range, replacementString: text) else {
            return
        }
        replaceCharacters(in: range, with: text)
        didChangeText()
        setSelectedRange(NSRange(location: range.location + (text as NSString).length, length: 0))
    }
}
