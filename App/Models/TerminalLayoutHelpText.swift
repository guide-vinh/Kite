import Foundation

/// The terminal layout switch's names (ADR 2026-12-04 terminal-layout-mode): "Show Terminals as Tabs" / "Show
/// Terminals in Panel" for the menu item, the context menus and VoiceOver, and the buttons' tooltips with the current
/// keymap's key for ⌃⌘T ("Show Terminals as Tabs (⌃⌘T)"; without a key just the name).
enum TerminalLayoutHelpText {
    private static let table = "Terminal"

    /// The name of the switch to `target`. `bundle` selects the string table (a language's `.lproj` in tests).
    static func title(to target: TerminalLayoutMode, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch target {
        case .tabs:
            String(localized: "terminal.layout.showAsTabs", table: table, bundle: bundle, locale: locale)
        case .split:
            String(localized: "terminal.layout.showInPanel", table: table, bundle: bundle, locale: locale)
        }
    }

    /// The button's tooltip: the name with the key.
    static func help(
        to target: TerminalLayoutMode, keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        guard let key = keymap.shortcut(for: .moveTerminalTab)?.displayText(bundle: bundle, locale: locale) else {
            return title(to: target, bundle: bundle, locale: locale)
        }
        switch target {
        case .tabs:
            return String(
                localized: "terminal.layout.showAsTabs.help", defaultValue: "Show Terminals as Tabs (\(key))",
                table: table, bundle: bundle, locale: locale
            )
        case .split:
            return String(
                localized: "terminal.layout.showInPanel.help", defaultValue: "Show Terminals in Panel (\(key))",
                table: table, bundle: bundle, locale: locale
            )
        }
    }
}
