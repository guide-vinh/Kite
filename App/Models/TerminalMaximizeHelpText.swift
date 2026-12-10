import Foundation

/// The terminal header's maximize button: its tooltip ("Maximize Terminal (⇧⌘')", or "Restore Layout (⇧⌘')" while
/// maximized, with the current keymap's key; without a key just the name) and its VoiceOver label.
enum TerminalMaximizeHelpText {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the shortcut.
    static func text(
        isMaximized: Bool, keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let shortcut = keymap.shortcut(for: .toggleMaximizeTerminal)?.displayText(bundle: bundle, locale: locale)
        switch (isMaximized, shortcut) {
        case let (false, shortcut?):
            return String(
                localized: "terminal.maximize.help", defaultValue: "Maximize Terminal (\(shortcut))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let (true, shortcut?):
            return String(
                localized: "terminal.restoreLayout.help", defaultValue: "Restore Layout (\(shortcut))",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case (false, nil):
            return label(bundle: bundle, locale: locale)
        case (true, nil):
            return String(localized: "terminal.restoreLayout", table: "Terminal", bundle: bundle, locale: locale)
        }
    }

    /// The VoiceOver label, the same in both states (the selected trait says whether it is on).
    static func label(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.maximize", table: "Terminal", bundle: bundle, locale: locale)
    }
}
