import Foundation

/// Builds and filters the rows of Settings → Keymap (pure: tests pass a language bundle).
enum KeymapTable {
    /// Every action in `ShortcutAction` order with its shortcut in `keymap` (or "None"), then the fixed keys.
    static func rows(for keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> [KeymapRow] {
        let none = String(localized: "settings.keymap.none", table: "Settings", bundle: bundle, locale: locale)
        let actions = ShortcutAction.allCases.map { action in
            let shortcut = keymap.shortcut(for: action)
            return KeymapRow(
                kind: .action(action),
                title: action.title(bundle: bundle, locale: locale),
                shortcutText: shortcut?.displayText(bundle: bundle, locale: locale) ?? none,
                isUnbound: shortcut == nil
            )
        }
        let fixed = FixedShortcut.allCases.map { fixed in
            KeymapRow(
                kind: .fixed(fixed),
                title: fixed.title(bundle: bundle, locale: locale),
                shortcutText: fixed.shortcut.displayText(bundle: bundle, locale: locale),
                isUnbound: false
            )
        }
        return actions + fixed
    }

    /// The rows whose name or shortcut text contains `query` (case- and diacritic-insensitive, so "dong" finds
    /// "dòng"; spaces around the query are ignored). An empty query keeps every row.
    static func filter(_ rows: [KeymapRow], query: String) -> [KeymapRow] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else {
            return rows
        }
        return rows.filter { row in
            contains(row.title, needle) || (!row.isUnbound && contains(row.shortcutText, needle))
        }
    }

    private static func contains(_ text: String, _ needle: String) -> Bool {
        text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
