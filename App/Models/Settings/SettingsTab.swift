import SwiftUI

/// The tabs of the Settings window, in tab bar order.
enum SettingsTab: String, CaseIterable, Hashable, Sendable {
    case general
    case editor
    case appearance
    case terminal
    /// The shell's behaviour (step 50 split): ⇧↩, new-tab folder, copy on select, the engine group.
    case shell
    case keymap

    /// The tab's label (Settings table).
    var titleKey: LocalizedStringKey {
        switch self {
        case .general: "settings.tab.general"
        case .editor: "settings.tab.editor"
        case .appearance: "settings.tab.appearance"
        case .terminal: "settings.tab.terminal"
        case .shell: "settings.tab.shell"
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
        case .shell: SymbolName.settingsShell
        case .keymap: SymbolName.settingsKeymap
        }
    }
}
