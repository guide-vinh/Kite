import Foundation

/// `ProjectSwitcherSource` over the project rail (open projects, with their avatars and status) and the Open Folder /
/// recents flow (`ProjectOpening`). Holds no state of its own.
@MainActor
final class ProjectSwitcherRailSource: ProjectSwitcherSource {
    private let rail: ProjectRailViewModel
    private let opener: any ProjectOpening

    init(rail: ProjectRailViewModel, opener: any ProjectOpening) {
        self.rail = rail
        self.opener = opener
    }

    var openProjects: [ProjectRailItem] {
        rail.items
    }

    var recentProjects: [RecentProjectItem] {
        rail.recentProjects
    }

    func refreshRecents() async {
        await opener.refreshAvailability()
    }

    func removeRecent(_ url: URL) {
        opener.removeRecent(url)
    }
}
