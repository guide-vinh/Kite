import Foundation

/// The action names of Settings → Keymap, from the Settings string table.
extension ShortcutAction {
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: titleKey, table: "Settings", bundle: bundle, locale: locale)
    }

    /// The catalog key of the name (one literal per action, so the compiler extracts each).
    private var titleKey: String.LocalizationValue {
        switch self {
        case .openFolder: "settings.keymap.action.openFolder"
        case .newTerminalTab: "settings.keymap.action.newTerminalTab"
        case .newAISession: "settings.keymap.action.newAISession"
        case .showCommandHistory: "settings.keymap.action.showCommandHistory"
        case .closeTerminalTab: "settings.keymap.action.closeTerminalTab"
        case .renameItem: "settings.keymap.action.renameItem"
        case .moveToTrash: "settings.keymap.action.moveToTrash"
        case .moveToTrashAlternate: "settings.keymap.action.moveToTrashAlternate"
        case .save: "settings.keymap.action.save"
        case .find: "settings.keymap.action.find"
        case .replace: "settings.keymap.action.replace"
        case .findNext: "settings.keymap.action.findNext"
        case .findPrevious: "settings.keymap.action.findPrevious"
        case .useSelectionForFind: "settings.keymap.action.useSelectionForFind"
        case .recentFiles: "settings.keymap.action.recentFiles"
        case .goToLine: "settings.keymap.action.goToLine"
        case .selectNextTab: "settings.keymap.action.selectNextTab"
        case .selectPreviousTab: "settings.keymap.action.selectPreviousTab"
        case .selectNextTabAlternate: "settings.keymap.action.selectNextTabAlternate"
        case .selectPreviousTabAlternate: "settings.keymap.action.selectPreviousTabAlternate"
        case .quickOpen: "settings.keymap.action.quickOpen"
        case .findInFiles: "settings.keymap.action.findInFiles"
        case .findAction: "settings.keymap.action.findAction"
        case .showFilesToolWindow: "settings.keymap.action.showFilesToolWindow"
        case .showChangesToolWindow: "settings.keymap.action.showChangesToolWindow"
        case .showChangesToolWindowAlternate: "settings.keymap.action.showChangesToolWindowAlternate"
        case .showSearchToolWindow: "settings.keymap.action.showSearchToolWindow"
        case .showTerminalToolWindow: "settings.keymap.action.showTerminalToolWindow"
        case .toggleMaximizeTerminal: "settings.keymap.action.toggleMaximizeTerminal"
        case .codeFontBigger: "settings.keymap.action.codeFontBigger"
        case .codeFontBiggerAlternate: "settings.keymap.action.codeFontBiggerAlternate"
        case .codeFontSmaller: "settings.keymap.action.codeFontSmaller"
        case .codeFontActualSize: "settings.keymap.action.codeFontActualSize"
        case .markdownPreview: "settings.keymap.action.markdownPreview"
        case .deleteLine: "settings.keymap.action.deleteLine"
        case .toggleLineComment: "settings.keymap.action.toggleLineComment"
        case .duplicateLine: "settings.keymap.action.duplicateLine"
        case .moveLineUp: "settings.keymap.action.moveLineUp"
        case .moveLineDown: "settings.keymap.action.moveLineDown"
        case .selectNextOccurrence: "settings.keymap.action.selectNextOccurrence"
        case .foldRegion: "settings.keymap.action.foldRegion"
        case .unfoldRegion: "settings.keymap.action.unfoldRegion"
        case .foldAll: "settings.keymap.action.foldAll"
        case .unfoldAll: "settings.keymap.action.unfoldAll"
        case .branches: "settings.keymap.action.branches"
        case .stageAll: "settings.keymap.action.stageAll"
        case .unstageAll: "settings.keymap.action.unstageAll"
        case .commit: "settings.keymap.action.commit"
        case .nextDiffHunk: "settings.keymap.action.nextDiffHunk"
        case .previousDiffHunk: "settings.keymap.action.previousDiffHunk"
        case .switchProject: "settings.keymap.action.switchProject"
        case .goToProject1: "settings.keymap.action.goToProject1"
        case .goToProject2: "settings.keymap.action.goToProject2"
        case .goToProject3: "settings.keymap.action.goToProject3"
        case .goToProject4: "settings.keymap.action.goToProject4"
        case .goToProject5: "settings.keymap.action.goToProject5"
        case .goToProject6: "settings.keymap.action.goToProject6"
        case .goToProject7: "settings.keymap.action.goToProject7"
        case .goToProject8: "settings.keymap.action.goToProject8"
        case .goToProject9: "settings.keymap.action.goToProject9"
        }
    }
}
