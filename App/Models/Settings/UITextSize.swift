import SwiftUI

/// The text size of the whole interface (sidebar, tabs, popups, rail, Welcome, Settings), chosen in Settings >
/// Appearance > Text size. The editor and terminal text keep their own sizes. Medium is today's look.
///
/// The raw values are the stored settings values; an unknown stored value decodes to the default
/// (`AppSettings.uiTextSize.defaultValue`).
enum UITextSize: String, Codable, CaseIterable, Sendable {
    case small
    case medium
    case large
    case extraLarge

    /// The option's title in the Settings picker (`Settings` table).
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: titleKey, table: "Settings", bundle: bundle, locale: locale)
    }

    private var titleKey: String.LocalizationValue {
        switch self {
        case .small: "settings.appearance.textSize.small"
        case .medium: "settings.appearance.textSize.medium"
        case .large: "settings.appearance.textSize.large"
        case .extraLarge: "settings.appearance.textSize.extraLarge"
        }
    }

    /// The scale every UI font and length is resolved with.
    var scale: UIScale {
        switch self {
        case .small: UIScale(factor: TextScale.smallFactor)
        case .medium: UIScale.medium
        case .large: UIScale(factor: TextScale.largeFactor)
        case .extraLarge: UIScale(factor: TextScale.extraLargeFactor)
        }
    }
}
