import CoreKit
import Foundation

/// STATEFIX: UI state brought back after a relaunch, per project or repository (at most
/// `Limits.maxRememberedStateProjects`, the most recently written first).
extension AppSettings {
    /// The file tree's expanded folders per project (`FileTreeViewModel+Expansion`).
    static let treeExpandedFolders = SettingsKey<[TreeExpansionRecord]>(name: "tree.expandedFolders", defaultValue: [])
    /// The commit message draft per repository root (`CommitViewModel+Draft`); an amend's message and an unedited
    /// merge message are not drafts.
    static let commitDrafts = SettingsKey<[CommitDraftRecord]>(name: "git.commitDrafts", defaultValue: [])
    /// The Run segment's latest run per project, its result and problems only (`RunPanelViewModel+Remember`).
    static let runResults = SettingsKey<[RunResultRecord]>(name: "run.latestResults", defaultValue: [])
}
