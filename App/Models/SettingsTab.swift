import SwiftUI

/// The tabs of the Settings window, in tab bar order.
enum SettingsTab: String, CaseIterable, Hashable, Sendable {
    case general
    case editor
    case appearance
    case terminal
    case keymap

    /// The tab's label (Settings table).
    var titleKey: LocalizedStringKey {
        switch self {
        case .general: "settings.tab.general"
        case .editor: "settings.tab.editor"
        case .appearance: "settings.tab.appearance"
        case .terminal: "settings.tab.terminal"
        case .keymap: "settings.tab.keymap"
        }
    }

    /// The tab's SF Symbol.
    var symbolName: String {
        switch self {
        case .general: SymbolName.settingsGeneral
        case .editor: SymbolName.settingsEditor
        case .appearance: SymbolName.settingsAppearance
        case .terminal: SymbolName.settingsTerminal
        case .keymap: SymbolName.settingsKeymap
        }
    }
}
