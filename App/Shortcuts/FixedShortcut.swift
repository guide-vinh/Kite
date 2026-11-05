import Foundation

/// A key that Kite lists in Settings → Keymap but that no preset can change.
enum FixedShortcut: CaseIterable, Hashable, Sendable {
    /// Settings… (⌘,), SwiftUI's Settings scene.
    case settings
    /// Search Everywhere (⇧⇧, Shift tapped twice): not a key equivalent but the double-⇧ monitor
    /// (`DoubleShiftMonitor`), the same in every preset.
    case searchEverywhere

    /// The key combination, for a fixed key that is one (`nil` for double-⇧).
    var shortcut: Shortcut? {
        switch self {
        case .settings: ShortcutRegistry.settings
        case .searchEverywhere: nil
        }
    }

    /// The keys as Settings → Keymap shows them: "⌘," or "⇧⇧".
    func displayText(bundle: Bundle = .main, locale: Locale = .current) -> String {
        if let shortcut {
            return shortcut.displayText(bundle: bundle, locale: locale)
        }
        let shift = ShortcutModifier.shift.glyph(bundle: bundle, locale: locale)
        return shift + shift
    }

    /// The name shown in Settings → Keymap.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .settings:
            String(localized: "settings.keymap.fixed.settings", table: "Settings", bundle: bundle, locale: locale)
        case .searchEverywhere:
            String(
                localized: "settings.keymap.fixed.searchEverywhere", table: "Settings", bundle: bundle, locale: locale
            )
        }
    }
}
