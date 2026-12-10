import AppKit
import SwiftUI

/// The inline field a terminal pill shows while it is being renamed (FR-TERM-17): prefilled with the pill's current
/// name. It is an AppKit field that takes the keyboard as soon as it joins the window (`FocusOnAppearTextField`;
/// AppKit selects the whole text as it does), so the keyboard does not depend on a SwiftUI focus request made while
/// the context menu is still closing. Return commits, Escape cancels, and losing the keyboard (a click elsewhere)
/// commits, but only after the field had it (`TerminalTabRenameFocus`). An empty name clears the custom name (the view
/// model decides).
struct TerminalTabRenameField: NSViewRepresentable {
    let initialName: String
    /// The title's point size (the pill's or the editor tab's, at the UI text size).
    let pointSize: CGFloat
    /// The title is on the selected pill or tab (medium weight, as its text).
    let isEmphasized: Bool
    let onCommit: (String) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCommit: onCommit, onCancel: onCancel)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = FocusOnAppearTextField(string: initialName)
        field.traces = true
        RenameFocusTrace.log("field made name=\(initialName.count) chars")
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.textColor = .labelColor
        field.usesSingleLineMode = true
        field.cell?.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let locale = context.environment.locale
        field.setAccessibilityLabel(String(
            localized: "terminal.tab.renameField", table: "Terminal",
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ))
        field.delegate = context.coordinator
        let coordinator = context.coordinator
        field.onTookFocus = { [weak coordinator] in
            coordinator?.focus.gainFocus()
        }
        updateNSView(field, context: context)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.onCommit = onCommit
        context.coordinator.onCancel = onCancel
        let font = NSFont.systemFont(ofSize: pointSize, weight: isEmphasized ? .medium : .regular)
        if field.font != font {
            field.font = font
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var onCommit: (String) -> Void
        var onCancel: () -> Void
        var focus = TerminalTabRenameFocus()

        init(onCommit: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
            self.onCommit = onCommit
            self.onCancel = onCancel
        }

        /// The field editor resigned: the keyboard went elsewhere (Return and Escape are handled before it).
        func controlTextDidEndEditing(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else {
                return
            }
            let ending = focus.loseFocus()
            RenameFocusTrace.log("controlTextDidEndEditing hadFocus=\(focus.hadFocus) ending=\(String(describing: ending))")
            end(ending, name: field.stringValue)
        }

        /// Return commits, Escape cancels; other commands are the field editor's own.
        func control(_: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                end(focus.submit(), name: textView.string)
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                end(focus.cancel(), name: textView.string)
                return true
            default:
                return false
            }
        }

        private func end(_ ending: TerminalTabRenameFocus.Ending?, name: String) {
            switch ending {
            case .commit:
                onCommit(name)
            case .cancel:
                onCancel()
            case nil:
                break
            }
        }
    }
}
