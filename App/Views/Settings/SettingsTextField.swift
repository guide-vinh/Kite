import AppKit
import SwiftUI

/// A Settings text field (the AI Session command, the Keymap search): a borderless `NSTextField` in the Settings row
/// font with an explicit height (`Layout.settingsTextFieldTextHeight`), so its height never goes through SwiftUI's
/// `TextField` layout. There, a field now and then kept a height measured with a 13 pt font while it drew Extra Large
/// text (16 pt instead of 20 pt), so the text sat 2 pt low (briefs N1c and V1a; ADR 0040 did the same for the Find in
/// Files fields). The text and the placeholder take the theme's Settings colours. `isFocused` follows
/// the keyboard: it is set while the field edits, and setting it to `true` gives the field the keyboard.
struct SettingsTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    /// The field's VoiceOver label.
    let accessibilityLabel: String
    @Binding var isFocused: Bool
    /// No automatic spelling correction, text replacement or smart quotes and dashes (a command line).
    var disablesAutocorrection = false

    func makeCoordinator() -> SettingsTextFieldCoordinator {
        SettingsTextFieldCoordinator(text: $text, isFocused: $isFocused)
    }

    func makeNSView(context: Context) -> SettingsNativeTextField {
        let field = SettingsNativeTextField(string: text)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.delegate = context.coordinator
        field.cell?.isScrollable = true
        field.cell?.lineBreakMode = .byClipping
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if disablesAutocorrection, let cell = field.cell as? FindPopupFieldCell {
            cell.fieldEditor = context.coordinator.makePlainFieldEditor()
        }
        field.onFocusChange = { [weak coordinator = context.coordinator] in coordinator?.focusChanged(to: $0) }
        return field
    }

    func updateNSView(_ field: SettingsNativeTextField, context: Context) {
        let coordinator = context.coordinator
        coordinator.text = $text
        coordinator.isFocused = $isFocused
        let style = SettingsTextFieldStyle(
            scale: context.environment.uiScale, theme: context.environment.palette.theme
        )
        if coordinator.style != style {
            coordinator.style = style
            field.font = style.font
            field.textColor = style.textColor
        }
        field.placeholderAttributedString = style.placeholder(placeholder)
        field.setAccessibilityLabel(accessibilityLabel)
        coordinator.show(text, in: field)
        if isFocused, !field.isEditing {
            field.requestFocus()
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView _: SettingsNativeTextField, context: Context) -> CGSize? {
        CGSize(
            width: proposal.width ?? 0,
            height: Layout.settingsTextFieldTextHeight.height(at: context.environment.uiScale)
        )
    }
}
