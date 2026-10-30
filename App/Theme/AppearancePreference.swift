import SwiftUI

/// The app-wide appearance the user chose: follow the system, or force light or dark.
///
/// The raw values are the stored settings values; an unknown stored value decodes to the default
/// (`AppSettings.appearance.defaultValue`).
enum AppearancePreference: String, CaseIterable, Codable, Sendable {
    case system
    case light
    case dark

    /// The option's title in the Settings picker (`Settings` table).
    var titleKey: LocalizedStringKey {
        switch self {
        case .system: "settings.appearance.mode.system"
        case .light: "settings.appearance.mode.light"
        case .dark: "settings.appearance.mode.dark"
        }
    }
}
