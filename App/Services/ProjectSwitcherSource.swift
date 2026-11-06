import Foundation

/// What the project quick switcher reads (`ProjectSwitcherRailSource`; a fake in tests). Reads are observation-tracked
/// when the implementation's are, so the rows follow opens, closes, git status and folder checks live.
@MainActor
protocol ProjectSwitcherSource: AnyObject {
    /// The open projects, in rail order.
    var openProjects: [ProjectRailItem] { get }
    /// The recent projects that are not open, most recent first (missing folders marked, not removed).
    var recentProjects: [RecentProjectItem] { get }
    /// Re-checks which recent folders still exist; each result lands in `recentProjects` as it comes.
    func refreshRecents() async
    /// Drops one project from the recents (an explicit user action).
    func removeRecent(_ url: URL)
}
