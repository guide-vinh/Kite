import AppKit

/// `FindPopupTextField`'s link to its `NSTextField`: passes edits out and the view model's text in.
@MainActor
final class FindPopupTextFieldCoordinator: NSObject, NSTextFieldDelegate {
    var onTextChange: (String) -> Void
    var keys: FindPopupKeys?
    var onSubmit: (() -> Void)?
    /// The UI text size the field's font was last set for (`nil` until the first update).
    var fontScale: UIScale?
    /// The focus request the field last answered (`nil` until the first one).
    var focusRequest: Int?

    init(onTextChange: @escaping (String) -> Void, keys: FindPopupKeys?, onSubmit: (() -> Void)?) {
        self.onTextChange = onTextChange
        self.keys = keys
        self.onSubmit = onSubmit
    }

    /// The query's field editor, with the keys of the moment and no text checking (`QueryFieldEditor`).
    func makeFieldEditor() -> FindPopupFieldEditor {
        let editor = FindPopupFieldEditor(frame: .zero)
        editor.isFieldEditor = true
        editor.allowsUndo = true
        QueryFieldEditor.turnOffTextChecking(in: editor)
        editor.keyHandler = { [weak self] event in
            self?.keys?.handle(event) ?? false
        }
        return editor
    }

    /// Shows `text` unless an input method is composing in `field`: a write would end the composition. The composition
    /// reports its own text when it ends (`controlTextDidChange`).
    func show(_ text: String, in field: NSTextField) {
        if let editor = field.currentEditor() as? NSTextView, editor.hasMarkedText() {
            return
        }
        guard field.stringValue != text else {
            return
        }
        field.stringValue = text
        // Text from outside leaves the caret at its end, not the whole text selected.
        (field.currentEditor() as? NSTextView)?.setSelectedRange(NSRange(location: text.utf16.count, length: 0))
    }

    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertNewline(_:)), let onSubmit else {
            return false
        }
        onSubmit()
        return true
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else {
            return
        }
        // The editor's own text: asking the field while an input method composes would make it validate the edit.
        onTextChange((field.currentEditor() as? NSTextView)?.string ?? field.stringValue)
    }
}
