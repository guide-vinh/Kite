import Foundation

/// A key that Kite lists in Settings → Keymap but does not own, so no preset can change it.
enum FixedShortcut: CaseIterable, Hashable, Sendable {
    /// Settings… (⌘,), SwiftUI's Settings scene.
    case settings

    var shortcut: Shortcut {
        switch self {
        case .settings: ShortcutRegistry.settings
        }
    }

    /// The name shown in Settings → Keymap.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .settings:
            String(localized: "settings.keymap.fixed.settings", table: "Settings", bundle: bundle, locale: locale)
        }
    }
}
