import SwiftUI

/// The text size of the sidebar lists (file tree, Changes, Find in Files) and the tab strip labels, chosen in
/// Settings > Appearance (modelled on macOS's own sidebar sizes). Medium is the original look.
///
/// The raw values are the stored settings values; an unknown stored value decodes to the default
/// (`AppSettings.sidebarTextSize.defaultValue`).
enum SidebarTextSize: String, Codable, CaseIterable, Sendable {
    case small
    case medium
    case large

    /// The option's title in the Settings picker (`Settings` table).
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: titleKey, table: "Settings", bundle: bundle, locale: locale)
    }

    private var titleKey: String.LocalizationValue {
        switch self {
        case .small: "settings.appearance.sidebarSize.small"
        case .medium: "settings.appearance.sidebarSize.medium"
        case .large: "settings.appearance.sidebarSize.large"
        }
    }
}
