import Foundation

/// The New Tab button's tooltip: "New Tab (⌘T)", with the shortcut read from the current keymap; just "New Tab" when
/// the action is unbound.
enum NewTabHelpText {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the shortcut.
    static func text(keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let shortcut = keymap.shortcut(for: .newTerminalTab)?.displayText(bundle: bundle, locale: locale) else {
            return String(localized: "terminal.newTab", table: "Terminal", bundle: bundle, locale: locale)
        }
        return String(
            localized: "terminal.newTab.help",
            defaultValue: "New Tab (\(shortcut))",
            table: "Terminal",
            bundle: bundle,
            locale: locale
        )
    }
}
