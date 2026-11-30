import AppKit
import SwiftUI

/// A text field of the Find in Files popup (the query and the two globs): a borderless `NSTextField` with an explicit
/// height (`textHeight`), so the height never goes through SwiftUI's text field layout. There, one field's measured
/// height could reach another field of the card at random (brief 30, cause D; ADR 0040).
///
/// `keys` (the query) get ↑/↓, Return and Esc with their modifiers (`FindPopupFieldEditor`). The field takes the
/// keyboard when `focusRequest` changes, first at its appearance; `nil` never does. Text comes in as `text` and goes
/// out through `onTextChange`; `text` is never written while an input method composes, which would end the composition.
struct FindPopupTextField: NSViewRepresentable {
    let text: String
    let placeholder: String
    /// The field's VoiceOver label.
    let accessibilityLabel: String
    let font: FontToken
    let textHeight: FindPopupFieldTextHeight
    var keys: FindPopupKeys?
    var focusRequest: Int?
    /// Return as a command (the keypad's Enter, which `keys` do not take).
    var onSubmit: (() -> Void)?
    let onTextChange: (String) -> Void

    func makeCoordinator() -> FindPopupTextFieldCoordinator {
        FindPopupTextFieldCoordinator(onTextChange: onTextChange, keys: keys, onSubmit: onSubmit)
    }

    func makeNSView(context: Context) -> FindPopupNativeField {
        let field = FindPopupNativeField(string: text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.delegate = context.coordinator
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.takesFocusOnUnhide = keys != nil // The query field (review C M1).
        field.mayTakeFocus = context.environment.popupScrimBehavior.isActive
        if let cell = field.cell as? FindPopupFieldCell {
            // Each field edits with its own field editor, with no text checking (`QueryFieldEditor`, MAINWAIT).
            cell.fieldEditor = keys != nil ? context.coordinator.makeFieldEditor() : QueryFieldEditor.make()
        }
        return field
    }

    func updateNSView(_ field: FindPopupNativeField, context: Context) {
        let coordinator = context.coordinator
        coordinator.onTextChange = onTextChange
        coordinator.keys = keys
        coordinator.onSubmit = onSubmit
        let scale = context.environment.uiScale
        if coordinator.fontScale != scale {
            coordinator.fontScale = scale
            field.font = .systemFont(ofSize: scale.textSize(font.size))
        }
        field.placeholderString = placeholder
        field.setAccessibilityLabel(accessibilityLabel)
        coordinator.show(text, in: field)
        if let focusRequest, coordinator.focusRequest != focusRequest {
            coordinator.focusRequest = focusRequest
            field.requestFocus()
        }
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView _: FindPopupNativeField, context: Context
    ) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: textHeight.height(at: context.environment.uiScale))
    }
}
