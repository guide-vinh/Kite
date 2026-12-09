import SwiftUI

/// Hide Terminal in the terminal panel's header, right after Maximize (ADR 2026-12-08 terminal-panel-buttons): the
/// 24 × 24 panel icon button. While maximized it restores the layout and hides the panel. Tooltip with the Terminal key
/// (`TerminalPanelHelpText`); VoiceOver reads the name.
struct TerminalHideButton: View {
    let hide: @MainActor () -> Void

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Button {
            hide()
        } label: {
            Image(systemName: SymbolName.hideTerminal)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .takesFirstClick() // UX1-12.
        .background(WindowMoveBlocker()) // Maximized, the header is the title-bar row: a drag on it moves no window.
        .accessibilityLabel(Text(verbatim: TerminalPanelHelpText.title(isShown: true, bundle: bundle, locale: locale)))
        .help(TerminalPanelHelpText.help(isShown: true, keymap: keymap, bundle: bundle, locale: locale))
    }
}
