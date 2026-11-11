import AppKit
import SwiftUI

/// `SettingsTextField`'s link to its `NSTextField`: passes edits and the keyboard focus out, and the text in.
@MainActor
final class SettingsTextFieldCoordinator: NSObject, NSTextFieldDelegate {
    var text: Binding<String>
    var isFocused: Binding<Bool>
    /// The style the field's font and colour were last set for (`nil` until the first update).
    var style: SettingsTextFieldStyle?

    init(text: Binding<String>, isFocused: Binding<Bool>) {
        self.text = text
        self.isFocused = isFocused
    }

    /// A field editor of the field's own with no automatic spelling correction, text replacement or smart quotes and
    /// dashes, which would change a command line as it is typed (the AI Session field; SwiftUI's
    /// `.autocorrectionDisabled()` did this before).
    func makePlainFieldEditor() -> NSTextView {
        let editor = NSTextView(frame: .zero)
        editor.isFieldEditor = true
        editor.allowsUndo = true
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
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

    /// The field took or gave up the keyboard.
    func focusChanged(to hasFocus: Bool) {
        if isFocused.wrappedValue != hasFocus {
            isFocused.wrappedValue = hasFocus
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else {
            return
        }
        // The editor's own text: asking the field while an input method composes would make it validate the edit.
        let value = (field.currentEditor() as? NSTextView)?.string ?? field.stringValue
        if text.wrappedValue != value {
            text.wrappedValue = value
        }
    }
}
