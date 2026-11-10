import Foundation

/// One project window as it is persisted (`AppSettings.projectWindows`): its id, its projects (canonical folder URLs,
/// in rail order) and the active one, which the window shows.
struct ProjectWindowRecord: Codable, Sendable, Equatable {
    let id: ProjectWindowID
    var projects: [URL]
    /// One of `projects`; `nil` only while `projects` is empty.
    var active: URL?

    /// `active` falls back to the first project when it is not one of `projects`.
    init(id: ProjectWindowID = ProjectWindowID(), projects: [URL], active: URL? = nil) {
        self.id = id
        self.projects = projects
        self.active = active.flatMap { projects.contains($0) ? $0 : nil } ?? projects.first
    }

    /// The window that holds the projects of the one-window-per-project builds (`AppSettings.openProjects`): all of
    /// them, active `lastOpened` when it is one of them, else the first. `nil` when there are none.
    static func migrated(openProjects: [URL], lastOpened: URL?) -> ProjectWindowRecord? {
        guard !openProjects.isEmpty else {
            return nil
        }
        return ProjectWindowRecord(projects: openProjects, active: lastOpened)
    }
}
