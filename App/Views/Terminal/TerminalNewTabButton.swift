import SwiftUI

/// The 24 × 24 New Tab button ("+", a 14 pt glyph): the terminal header's, and the editor strip's while the terminals
/// are editor tabs (ADR 2026-12-04 terminal-layout-mode, where the tab opens in the strip). Tooltip with ⌘T from the
/// keymap (`NewTabHelpText`).
struct TerminalNewTabButton: View {
    let viewModel: TerminalTabsViewModel

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        Button {
            viewModel.newTab()
        } label: {
            Image(systemName: SymbolName.newTab)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .takesFirstClick() // UX1-12 (a SwiftUI button already does; said here so it stays so).
        .disabled(!viewModel.canCreateTab)
        .accessibilityLabel(Text("terminal.newTab", tableName: "Terminal"))
        .help(NewTabHelpText.text(keymap: keymap, bundle: LocalizedBundle.bundle(for: locale), locale: locale))
    }
}
