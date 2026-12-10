import Foundation

/// The names of the buttons that show and hide the terminal panel (ADR 2026-12-08 terminal-panel-buttons): the
/// tooltips "Hide Terminal (⌥F12)" and "Show Terminal (⌥F12)" with the current keymap's key of the Terminal tool window
/// (without a key just the name), and the editor strip toggle's VoiceOver label.
enum TerminalPanelHelpText {
    private static let table = "Terminal"

    /// What a click does. `bundle` selects the string table (a language's `.lproj` in tests).
    static func title(isShown: Bool, bundle: Bundle = .main, locale: Locale = .current) -> String {
        isShown
            ? String(localized: "terminal.panel.hide", table: table, bundle: bundle, locale: locale)
            : String(localized: "terminal.panel.show", table: table, bundle: bundle, locale: locale)
    }

    /// The tooltip: what a click does, with the key.
    static func help(
        isShown: Bool, keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let action = ToolWindow.terminal.shortcutAction
        guard let key = keymap.shortcut(for: action)?.displayText(bundle: bundle, locale: locale) else {
            return title(isShown: isShown, bundle: bundle, locale: locale)
        }
        return isShown
            ? String(
                localized: "terminal.panel.hide.help", defaultValue: "Hide Terminal (\(key))",
                table: table, bundle: bundle, locale: locale
            )
            : String(
                localized: "terminal.panel.show.help", defaultValue: "Show Terminal (\(key))",
                table: table, bundle: bundle, locale: locale
            )
    }

    /// The toggle's VoiceOver label, the same in both states (the selected trait says whether the panel shows).
    static func toggleLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.panel.toggle", table: table, bundle: bundle, locale: locale)
    }
}
