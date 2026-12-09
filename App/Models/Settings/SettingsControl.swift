import Foundation

/// The Settings controls Search Everywhere's Settings tab can find (the settings catalog): each names its tab, its
/// title (the control's own label in that tab, from the Settings table) and search keywords (EN / VI, Search table).
/// Choosing one opens Settings on its tab with the control focused (`SettingsNavigationViewModel`).
enum SettingsControl: CaseIterable, Hashable, Sendable {
    case showHiddenFiles
    case respectGitignore
    case usesPreviewTab
    case projectOpenTarget
    case restoresTerminalTabs
    case appearanceMode
    case theme
    case editorFontSize
    case uiTextSize
    case sidebarTextSize
    case terminalTheme
    case terminalFont
    case terminalFontSize
    case terminalCursorShape
    case terminalCursorBlinks
    case shiftReturnSendsNewline
    case terminalNewTabFolder
    case terminalCopiesOnSelect
    case terminalOpensImagePathsOnClick
    case terminalOpensFolderPathsOnClick
    case terminalSecureInput
    case terminalPastesImagesIntoAgents
    case keymapPreset
    case keymapShortcuts
    case softWrapByDefault
    case showsWhitespace
    case autoClosesBrackets
    case trimsTrailingWhitespaceOnSave
    case ensuresFinalNewlineOnSave
    case restoresTerminalOutput
    case showsProjectIcons
    case shellIntegration
    case commandHistory
    case defaultAgent
    case namesClaudeSessions
    case resumesAgentsAfterUpdate
    case notifiesInBackground
    case longCommandNotification
    case menuBarSessions
    case menuBarUsage
    case chatLayout
    case checksForUpdates
    case editorTabWidth
    case usesTransparency
    case showsPathBar
    case optionAsMeta
    case scrollbackLines
    case scrollsToBottomOnInput

    var tab: SettingsTab {
        switch self {
        case .showHiddenFiles, .respectGitignore, .projectOpenTarget, .restoresTerminalTabs,
             .terminalPastesImagesIntoAgents, .restoresTerminalOutput, .showsProjectIcons, .shellIntegration,
             .commandHistory, .defaultAgent, .namesClaudeSessions, .resumesAgentsAfterUpdate, .notifiesInBackground,
             .longCommandNotification, .menuBarSessions, .menuBarUsage, .chatLayout, .checksForUpdates: .general
        case .usesPreviewTab, .softWrapByDefault, .showsWhitespace, .autoClosesBrackets, .trimsTrailingWhitespaceOnSave,
             .ensuresFinalNewlineOnSave, .editorTabWidth: .editor
        case .appearanceMode, .theme, .editorFontSize, .uiTextSize, .sidebarTextSize, .usesTransparency,
             .showsPathBar: .appearance
        case .terminalTheme, .terminalFont, .terminalFontSize, .terminalCursorShape, .terminalCursorBlinks: .terminal
        case .shiftReturnSendsNewline, .terminalNewTabFolder, .terminalCopiesOnSelect, .terminalOpensImagePathsOnClick,
             .terminalOpensFolderPathsOnClick, .terminalSecureInput, .optionAsMeta, .scrollbackLines,
             .scrollsToBottomOnInput: .shell
        case .keymapPreset, .keymapShortcuts: .keymap
        }
    }

    /// The control's label, as its Settings tab shows it.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: titleKey, table: "Settings", bundle: bundle, locale: locale)
    }

    /// Words that also find the control (synonyms, the setting's values), plus its tab's name.
    func keywords(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let own = String(localized: keywordsKey, table: "Search", bundle: bundle, locale: locale)
        return tab.title(bundle: bundle, locale: locale) + " " + own
    }

    /// One literal per control, so the compiler extracts each.
    private var titleKey: String.LocalizationValue {
        switch self {
        case .showHiddenFiles: "settings.general.showHidden"
        case .respectGitignore: "settings.general.respectGitignore"
        case .usesPreviewTab: "settings.general.usesPreviewTab"
        case .softWrapByDefault: "settings.editor.softWrap"
        case .showsWhitespace: "settings.editor.showWhitespace"
        case .autoClosesBrackets: "settings.editor.autoClose"
        case .trimsTrailingWhitespaceOnSave: "settings.editor.trimTrailingWhitespace"
        case .ensuresFinalNewlineOnSave: "settings.editor.finalNewline"
        case .projectOpenTarget: "settings.general.openProjectsIn"
        case .restoresTerminalTabs: "settings.general.restoresTerminalTabs"
        case .appearanceMode: "settings.appearance.mode"
        case .theme: "settings.appearance.theme"
        case .editorFontSize: "settings.appearance.editorSize"
        case .uiTextSize: "settings.appearance.textSize"
        case .sidebarTextSize: "settings.appearance.sidebarSize"
        case .terminalTheme: "settings.terminal.theme"
        case .terminalFont: "settings.terminal.font"
        case .terminalFontSize: "settings.terminal.size"
        case .terminalCursorShape: "settings.terminal.cursor.shape"
        case .terminalCursorBlinks: "settings.terminal.cursor.blink"
        case .shiftReturnSendsNewline: "settings.terminal.behavior.shiftReturn"
        case .terminalNewTabFolder: "settings.terminal.behavior.newTabFolder"
        case .terminalCopiesOnSelect: "settings.terminal.behavior.copyOnSelect"
        case .terminalOpensImagePathsOnClick: "settings.terminal.behavior.imageClick"
        case .terminalOpensFolderPathsOnClick: "settings.terminal.behavior.folderClick"
        case .terminalSecureInput: "settings.terminal.behavior.secureInput"
        case .terminalPastesImagesIntoAgents: "settings.terminal.behavior.pasteImages"
        case .keymapPreset: "settings.keymap.preset"
        case .keymapShortcuts: "settings.keymap.shortcuts"
        case .restoresTerminalOutput: "settings.general.restoresTerminalOutput"
        case .showsProjectIcons: "settings.general.showsProjectIcons"
        case .shellIntegration: "settings.general.shellIntegration"
        case .commandHistory: "settings.general.commandHistory"
        case .defaultAgent: "settings.general.aiSession.defaultAgent"
        case .namesClaudeSessions: "settings.general.aiAgents.namesSessions"
        case .resumesAgentsAfterUpdate: "settings.general.aiAgents.resumesAfterUpdate"
        case .notifiesInBackground: "settings.shell.notifications.background"
        case .longCommandNotification: "settings.shell.notifications.longCommand"
        case .menuBarSessions: "settings.general.aiAgents.menuBar"
        case .menuBarUsage: "settings.general.aiAgents.menuBarUsage"
        case .chatLayout: "settings.general.aiAgents.chatView"
        case .checksForUpdates: "settings.general.checksForUpdates"
        case .editorTabWidth: "settings.editor.tabWidth"
        case .usesTransparency: "settings.appearance.transparency"
        case .showsPathBar: "settings.appearance.pathBar"
        case .optionAsMeta: "settings.terminal.engine.optionAsMeta"
        case .scrollbackLines: "settings.terminal.engine.scrollback"
        case .scrollsToBottomOnInput: "settings.terminal.engine.scrollToBottomOnInput"
        }
    }

    private var keywordsKey: String.LocalizationValue {
        switch self {
        case .showHiddenFiles: "searchEverywhere.settings.keywords.showHiddenFiles"
        case .respectGitignore: "searchEverywhere.settings.keywords.respectGitignore"
        case .usesPreviewTab: "searchEverywhere.settings.keywords.usesPreviewTab"
        case .softWrapByDefault: "searchEverywhere.settings.keywords.softWrapByDefault"
        case .showsWhitespace: "searchEverywhere.settings.keywords.showsWhitespace"
        case .autoClosesBrackets: "searchEverywhere.settings.keywords.autoClosesBrackets"
        case .trimsTrailingWhitespaceOnSave: "searchEverywhere.settings.keywords.trimsTrailingWhitespaceOnSave"
        case .ensuresFinalNewlineOnSave: "searchEverywhere.settings.keywords.ensuresFinalNewlineOnSave"
        case .projectOpenTarget: "searchEverywhere.settings.keywords.projectOpenTarget"
        case .restoresTerminalTabs: "searchEverywhere.settings.keywords.restoresTerminalTabs"
        case .appearanceMode: "searchEverywhere.settings.keywords.appearanceMode"
        case .theme: "searchEverywhere.settings.keywords.theme"
        case .editorFontSize: "searchEverywhere.settings.keywords.editorFontSize"
        case .uiTextSize: "searchEverywhere.settings.keywords.uiTextSize"
        case .sidebarTextSize: "searchEverywhere.settings.keywords.sidebarTextSize"
        case .terminalTheme: "searchEverywhere.settings.keywords.terminalTheme"
        case .terminalFont: "searchEverywhere.settings.keywords.terminalFont"
        case .terminalFontSize: "searchEverywhere.settings.keywords.terminalFontSize"
        case .terminalCursorShape: "searchEverywhere.settings.keywords.terminalCursorShape"
        case .terminalCursorBlinks: "searchEverywhere.settings.keywords.terminalCursorBlinks"
        case .shiftReturnSendsNewline: "searchEverywhere.settings.keywords.shiftReturnSendsNewline"
        case .terminalNewTabFolder: "searchEverywhere.settings.keywords.terminalNewTabFolder"
        case .terminalCopiesOnSelect: "searchEverywhere.settings.keywords.terminalCopiesOnSelect"
        case .terminalOpensImagePathsOnClick: "searchEverywhere.settings.keywords.terminalOpensImagePathsOnClick"
        case .terminalOpensFolderPathsOnClick: "searchEverywhere.settings.keywords.terminalOpensFolderPathsOnClick"
        case .terminalSecureInput: "searchEverywhere.settings.keywords.terminalSecureInput"
        case .terminalPastesImagesIntoAgents: "searchEverywhere.settings.keywords.terminalPastesImagesIntoAgents"
        case .keymapPreset: "searchEverywhere.settings.keywords.keymapPreset"
        case .keymapShortcuts: "searchEverywhere.settings.keywords.keymapShortcuts"
        case .restoresTerminalOutput: "searchEverywhere.settings.keywords.restoresTerminalOutput"
        case .showsProjectIcons: "searchEverywhere.settings.keywords.showsProjectIcons"
        case .shellIntegration: "searchEverywhere.settings.keywords.shellIntegration"
        case .commandHistory: "searchEverywhere.settings.keywords.commandHistory"
        case .defaultAgent: "searchEverywhere.settings.keywords.defaultAgent"
        case .namesClaudeSessions: "searchEverywhere.settings.keywords.namesClaudeSessions"
        case .resumesAgentsAfterUpdate: "searchEverywhere.settings.keywords.resumesAgentsAfterUpdate"
        case .notifiesInBackground: "searchEverywhere.settings.keywords.notifiesInBackground"
        case .longCommandNotification: "searchEverywhere.settings.keywords.longCommandNotification"
        case .menuBarSessions: "searchEverywhere.settings.keywords.menuBarSessions"
        case .menuBarUsage: "searchEverywhere.settings.keywords.menuBarUsage"
        case .chatLayout: "searchEverywhere.settings.keywords.chatLayout"
        case .checksForUpdates: "searchEverywhere.settings.keywords.checksForUpdates"
        case .editorTabWidth: "searchEverywhere.settings.keywords.editorTabWidth"
        case .usesTransparency: "searchEverywhere.settings.keywords.usesTransparency"
        case .showsPathBar: "searchEverywhere.settings.keywords.showsPathBar"
        case .optionAsMeta: "searchEverywhere.settings.keywords.optionAsMeta"
        case .scrollbackLines: "searchEverywhere.settings.keywords.scrollbackLines"
        case .scrollsToBottomOnInput: "searchEverywhere.settings.keywords.scrollsToBottomOnInput"
        }
    }
}
