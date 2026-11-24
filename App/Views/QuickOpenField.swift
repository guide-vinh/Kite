import AppKit
import SwiftUI

/// The Quick Open card's query field (Quick Open, Recent Files, Go to Line, Search Everywhere): a borderless
/// `NSTextField` that takes keyboard focus when it appears and maps the field editor's commands to the card — ↑/↓
/// (`moveUp:`/`moveDown:`) move the selection, Return (`insertNewline:`) confirms, Esc (`cancelOperation:`) dismisses,
/// Tab / ⇧Tab (`insertTab:`/`insertBacktab:`) switch the card's tabs when it has some. AppKit delivers these as
/// commands to the field's delegate, so the caret never moves and SwiftUI key handling is not involved. ⌘↩ is no field
/// editor command, so the field itself takes it as a key equivalent (`FocusOnAppearTextField.onCommandReturn`).
/// `installFocusRestorer`, when given, receives the action that gives the keyboard back to the view that had it before
/// the field took it. Its font follows the UI text size (`\.uiScale`), set again only when the scale changes.
struct QuickOpenField: NSViewRepresentable {
    let viewModel: any QuickOpenFieldModel
    let placeholder: String
    /// The field's VoiceOver label.
    let accessibilityLabel: String
    /// Point size of the text before the UI text size scales it.
    var fontSize: CGFloat = Layout.quickOpenFieldFontSize
    var installFocusRestorer: ((@escaping @MainActor () -> Void) -> Void)?
    /// ⌘⌫ belongs to the card (`FocusOnAppearTextField.claimsCommandDelete`).
    var claimsCommandDelete = false

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = FocusOnAppearTextField(string: viewModel.query)
        field.mayTakeFocus = context.environment.popupScrimBehavior.isActive
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = placeholder
        field.setAccessibilityLabel(accessibilityLabel)
        field.delegate = context.coordinator
        field.cell?.lineBreakMode = .byTruncatingTail
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let coordinator = context.coordinator
        field.onCommandReturn = { [weak coordinator] in
            coordinator?.viewModel.confirmAlternate() ?? false
        }
        field.claimsCommandDelete = claimsCommandDelete
        installFocusRestorer? { [weak field] in
            field?.restorePreviousFocus()
        }
        updateNSView(field, context: context)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.viewModel = viewModel
        let scale = context.environment.uiScale
        if context.coordinator.fontScale != scale {
            context.coordinator.fontScale = scale
            field.font = .systemFont(ofSize: scale.textSize(fontSize))
        }
        field.placeholderString = placeholder
        if field.stringValue != viewModel.query {
            field.stringValue = viewModel.query
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var viewModel: any QuickOpenFieldModel
        /// The UI text size the field's font was last set for (`nil` until the first update).
        var fontScale: UIScale?

        init(viewModel: any QuickOpenFieldModel) {
            self.viewModel = viewModel
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            viewModel.query = field.stringValue
        }

        /// The field editor's commands: handled ones return `true`, so AppKit does not also perform them.
        func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.moveUp(_:)):
                viewModel.moveSelection(by: -1)
            case #selector(NSResponder.moveDown(_:)):
                viewModel.moveSelection(by: 1)
            case #selector(NSResponder.insertNewline(_:)):
                viewModel.confirm()
            case #selector(NSResponder.cancelOperation(_:)):
                viewModel.dismiss()
            case #selector(NSResponder.insertTab(_:)):
                return viewModel.switchTab(by: 1)
            case #selector(NSResponder.insertBacktab(_:)):
                return viewModel.switchTab(by: -1)
            case #selector(NSResponder.deleteToBeginningOfLine(_:)):
                return viewModel.deleteToBeginningOfLine()
            default:
                return false
            }
            return true
        }
    }
}
