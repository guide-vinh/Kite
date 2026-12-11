import SwiftUI

/// Where an opened project goes (Settings → General → Open projects in): into the current project window, where it
/// joins the rail and becomes the active project, or into a window of its own. The raw values are the stored settings
/// values; an unknown stored value decodes to the default (`AppSettings.projectOpenTarget.defaultValue`).
enum ProjectOpenTarget: String, CaseIterable, Codable, Sendable {
    case currentWindow
    case newWindow

    /// The option's title in the Settings picker (`Settings` table).
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: titleKey, table: "Settings", bundle: bundle, locale: locale)
    }

    private var titleKey: String.LocalizationValue {
        switch self {
        case .currentWindow: "settings.general.openProjectsIn.currentWindow"
        case .newWindow: "settings.general.openProjectsIn.newWindow"
        }
    }
}
