import Foundation

/// The keymap presets the user picks from in Settings → Keymap (`AppSettings.keymapPreset`).
enum KeymapPreset: String, CaseIterable, Codable, Sendable, Identifiable {
    /// IntelliJ IDEA's "macOS" keymap, adapted to Kite's actions (the default).
    case jetBrains
    /// Kite's shortcuts before keymap presets existed (Xcode / VS Code style), unchanged.
    case kiteClassic

    var id: Self {
        self
    }

    /// The preset's name in the Settings picker.
    func displayName(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .jetBrains:
            String(localized: "settings.keymap.preset.jetBrains", table: "Settings", bundle: bundle, locale: locale)
        case .kiteClassic:
            String(localized: "settings.keymap.preset.kiteClassic", table: "Settings", bundle: bundle, locale: locale)
        }
    }
}
