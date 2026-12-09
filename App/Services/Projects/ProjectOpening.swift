import Foundation

/// The Open Folder / recent projects flow the rail's footer uses (`ProjectPickerViewModel`; a fake in tests): the same
/// picker, validation, recents and error reporting as ⌘O and the Welcome window.
@MainActor
protocol ProjectOpening: AnyObject {
    /// The recent projects, most recent first (missing folders marked, not removed).
    var recentItems: [RecentProjectItem] { get }
    var hasRecentProjects: Bool { get }
    /// Shows the folder picker and validates the choice; `nil` when cancelled or failed (the error is reported).
    func openFolderFromPicker(reportingTo errors: WorkspaceErrorReporter?) async -> Project?
    /// Validates a recent project; `nil` when it failed (the error is reported).
    func openRecent(_ item: RecentProjectItem, reportingTo errors: WorkspaceErrorReporter?) async -> Project?
    /// Empties the recent projects list ("Clear Menu").
    func clearRecents()
    /// Drops one project from the recent projects list (an explicit user action).
    func removeRecent(_ url: URL)
    /// Re-checks which recent folders still exist; each result is applied as it lands.
    func refreshAvailability() async
}
