import Foundation
@testable import Kite

/// Scripted `ProjectOpening`: preset recents and pick result; records what was asked.
@MainActor
final class FakeProjectOpener: ProjectOpening {
    var recentItems: [RecentProjectItem] = []
    /// What Open Folder… returns (`nil`: cancelled).
    var pickResult: Project?
    private(set) var pickCount = 0
    private(set) var openedRecents: [URL] = []
    private(set) var clearCount = 0

    var hasRecentProjects: Bool {
        !recentItems.isEmpty
    }

    func openFolderFromPicker(reportingTo _: WorkspaceErrorReporter?) async -> Project? {
        pickCount += 1
        return pickResult
    }

    func openRecent(_ item: RecentProjectItem, reportingTo _: WorkspaceErrorReporter?) async -> Project? {
        openedRecents.append(item.url)
        return Project(url: item.url)
    }

    func clearRecents() {
        clearCount += 1
        recentItems = []
    }
}
