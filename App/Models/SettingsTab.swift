import SwiftUI

/// The tabs of the Settings window, in tab bar order.
enum SettingsTab: String, CaseIterable, Hashable, Sendable {
    case general
    case appearance
    case terminal

    /// The tab's label (Settings table).
    var titleKey: LocalizedStringKey {
        switch self {
        case .general: "settings.tab.general"
        case .appearance: "settings.tab.appearance"
        case .terminal: "settings.tab.terminal"
        }
    }

    /// The tab's SF Symbol.
    var symbolName: String {
        switch self {
        case .general: SymbolName.settingsGeneral
        case .appearance: SymbolName.settingsAppearance
        case .terminal: SymbolName.settingsTerminal
        }
    }
}
