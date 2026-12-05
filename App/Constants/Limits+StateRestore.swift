/// STATEFIX: how much UI state is remembered across a relaunch.
extension Limits {
    /// Projects whose file tree folders, Run result or commit draft (per repository) are remembered; the oldest is
    /// forgotten beyond this. As many as the recent projects list keeps.
    static let maxRememberedStateProjects = maxRecentProjects
    /// Expanded folders remembered per project's file tree (`AppSettings.treeExpandedFolders`); the deepest beyond this
    /// are dropped, so a launch lists at most this many folders to bring the tree back.
    static let maxRememberedExpandedFolders = 200
    /// Characters of a commit draft remembered per repository (`AppSettings.commitDrafts`); a longer draft is cut.
    static let maxRememberedCommitDraftLength = 20000
    /// Problems remembered with a project's latest run (`AppSettings.runResults`), the first ones in the list.
    static let maxRememberedRunProblems = 200
}
