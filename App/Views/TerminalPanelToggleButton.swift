import SwiftUI

/// The terminal panel's toggle at the trailing end of the editor area's top row (ADR 2026-12-08
/// terminal-panel-buttons): the 24 × 24 panel icon button, its toggled-on plate while the panel shows. Tooltip with the
/// Terminal key (`TerminalPanelHelpText`); VoiceOver reads "Terminal Panel", selected while it shows.
struct TerminalPanelToggleButton: View {
    let isShown: Bool
    let toggle: @MainActor () -> Void

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Button {
            toggle()
        } label: {
            Image(systemName: SymbolName.terminalPanel)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: isShown))
        .takesFirstClick() // UX1-12.
        .background(WindowMoveBlocker()) // A drag on it does not move the window (title-bar row).
        .accessibilityLabel(Text(verbatim: TerminalPanelHelpText.toggleLabel(bundle: bundle, locale: locale)))
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .help(TerminalPanelHelpText.help(isShown: isShown, keymap: keymap, bundle: bundle, locale: locale))
    }
}
