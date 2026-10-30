import Foundation

/// The New Tab button's tooltip: "New Tab (⌘T)", with the shortcut read from `ShortcutRegistry`.
enum NewTabHelpText {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the shortcut.
    static func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let shortcut = ShortcutRegistry.shortcut(for: .newTerminalTab).displayText(bundle: bundle, locale: locale)
        return String(
            localized: "terminal.newTab.help",
            defaultValue: "New Tab (\(shortcut))",
            table: "Terminal",
            bundle: bundle,
            locale: locale
        )
    }
}
