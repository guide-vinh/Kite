import AppKit

/// Sets `NSApplication.appearance` app-wide: `nil` follows the system; light and dark force Aqua / Dark Aqua. Every
/// window (and SwiftUI's `colorScheme`) follows it.
struct AppKitAppearanceApplier: AppAppearanceApplying {
    func apply(_ preference: AppearancePreference) {
        NSApplication.shared.appearance = Self.appearance(for: preference)
    }

    /// The `NSAppearance` for `preference`; `nil` means "follow the system".
    static func appearance(for preference: AppearancePreference) -> NSAppearance? {
        switch preference {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}
