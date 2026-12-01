import SwiftUI

/// The terminal header's Maximize Terminal button (brief 42 A item 6), after New Tab and New AI Session: the 24 × 24
/// panel icon button, its toggled-on plate while the terminal is maximized (`IconButtonStyle.isOn`), the arrows
/// pointing out (maximize) or in (restore). Tooltip with the current keymap's key (`TerminalMaximizeHelpText`);
/// VoiceOver reads "Maximize Terminal" with the selected trait while maximized.
struct TerminalMaximizeButton: View {
    let control: TerminalMaximizeControl
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        Button {
            control.toggle()
        } label: {
            Image(systemName: control.symbolName)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: control.isMaximized))
        .accessibilityLabel(Text(verbatim: TerminalMaximizeHelpText.label(
            bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )))
        .accessibilityAddTraits(control.accessibilityTraits)
        .help(TerminalMaximizeHelpText.text(
            isMaximized: control.isMaximized, keymap: keymap, bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        ))
    }
}
