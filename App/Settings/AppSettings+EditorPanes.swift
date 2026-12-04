import CoreKit

extension AppSettings {
    /// The editor divider's place per project (SPLIT, `EditorTabsViewModel+PaneRestore`), at most
    /// `Limits.maxRememberedEditorTabProjects` projects, the most recently written first. Which tabs were in which pane
    /// is kept with the tabs (`EditorTabRecord.isInSecondaryPane`, `TerminalTabRecord.isInSecondaryPane`).
    static let editorPaneFractions = SettingsKey<[EditorPaneFractionRecord]>(
        name: "editor.paneFractions", defaultValue: []
    )
}
