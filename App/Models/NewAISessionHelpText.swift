import Foundation

/// The New AI Session button's tooltip: "New AI Session (⇧⌘T)", with the shortcut read from the current keymap; just
/// "New AI Session" when the action is unbound.
enum NewAISessionHelpText {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the shortcut.
    static func text(keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let shortcut = keymap.shortcut(for: .newAISession)?.displayText(bundle: bundle, locale: locale) else {
            return String(localized: "terminal.newAISession", table: "Terminal", bundle: bundle, locale: locale)
        }
        return String(
            localized: "terminal.newAISession.help",
            defaultValue: "New AI Session (\(shortcut))",
            table: "Terminal",
            bundle: bundle,
            locale: locale
        )
    }
}
