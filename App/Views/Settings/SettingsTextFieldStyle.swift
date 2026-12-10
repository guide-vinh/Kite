import AppKit

/// The font and colours of a Settings text field (`SettingsTextField`) at a UI text size, in a theme: the Settings row
/// title's size (`Typography.settingsRowTitle`), the text in `SettingsControlStyle.textFieldText`, the placeholder in
/// `SettingsControlStyle.textFieldPlaceholder`. Dynamic colours, so they follow light and dark by themselves.
struct SettingsTextFieldStyle: Equatable {
    let scale: UIScale
    let theme: ThemeID

    var font: NSFont {
        .systemFont(ofSize: scale.resolvedSize(Typography.settingsRowTitle))
    }

    var textColor: NSColor {
        KiteTheme.nsColor(SettingsControlStyle.textFieldText, theme: theme)
    }

    /// `text` as the field's placeholder.
    func placeholder(_ text: String) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: KiteTheme.nsColor(SettingsControlStyle.textFieldPlaceholder, theme: theme),
        ])
    }
}
