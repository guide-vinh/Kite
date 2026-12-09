import Foundation

/// The Settings tabs' names (the toolbar's labels), for Search Everywhere's Settings rows and keywords.
extension SettingsTab {
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .general: String(localized: "settings.tab.general", table: "Settings", bundle: bundle, locale: locale)
        case .editor: String(localized: "settings.tab.editor", table: "Settings", bundle: bundle, locale: locale)
        case .appearance:
            String(localized: "settings.tab.appearance", table: "Settings", bundle: bundle, locale: locale)
        case .terminal: String(localized: "settings.tab.terminal", table: "Settings", bundle: bundle, locale: locale)
        case .shell: String(localized: "settings.tab.shell", table: "Settings", bundle: bundle, locale: locale)
        case .keymap: String(localized: "settings.tab.keymap", table: "Settings", bundle: bundle, locale: locale)
        }
    }
}
