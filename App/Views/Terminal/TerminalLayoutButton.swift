import SwiftUI

/// The terminal layout switch as a 24 × 24 icon button (ADR 2026-12-04 terminal-layout-mode): in the panel header
/// "Show Terminals as Tabs" (`target` `.tabs`), in the editor strip's trailing toolbar "Show Terminals in Panel"
/// (`.split`). The panel icon button's style, glyph size and hover; tooltip with ⌃⌘T from the keymap
/// (`TerminalLayoutHelpText`), VoiceOver reads the name.
struct TerminalLayoutButton: View {
    let target: TerminalLayoutMode
    var isEnabled = true
    /// The surface the button sits on (the panel header, or the editor strip's band).
    var surface: IconButtonSurface = .panel
    let action: @MainActor () -> Void

    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: target == .tabs ? SymbolName.terminalsAsTabs : SymbolName.terminalsInPanel)
                .uiFont(Typography.terminalNewTab)
        }
        .buttonStyle(IconButtonStyle(surface: surface))
        .takesFirstClick() // UX1-12.
        .disabled(!isEnabled)
        .accessibilityLabel(Text(verbatim: TerminalLayoutHelpText.title(
            to: target, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )))
        .help(TerminalLayoutHelpText.help(
            to: target, keymap: keymap, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ))
    }
}
