import Foundation

/// One project window as it is persisted (`AppSettings.projectWindows`): its id, its projects (canonical folder URLs,
/// in rail order), the active one, which the window shows, and whether it was in macOS full screen (MAXRESTORE).
struct ProjectWindowRecord: Codable, Sendable, Equatable {
    let id: ProjectWindowID
    var projects: [URL]
    /// One of `projects`; `nil` only while `projects` is empty.
    var active: URL?
    /// The window is in full screen: set when it enters, cleared when the user leaves it; a restored window enters it
    /// again (`FullScreenRestorer`). Stored only when `true`, so records of earlier builds read as `false`.
    var isFullScreen: Bool

    /// `active` falls back to the first project when it is not one of `projects`.
    init(id: ProjectWindowID = ProjectWindowID(), projects: [URL], active: URL? = nil, isFullScreen: Bool = false) {
        self.id = id
        self.projects = projects
        self.active = active.flatMap { projects.contains($0) ? $0 : nil } ?? projects.first
        self.isFullScreen = isFullScreen
    }

    private enum CodingKeys: String, CodingKey {
        case id, projects, active, isFullScreen
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(ProjectWindowID.self, forKey: .id)
        projects = try container.decode([URL].self, forKey: .projects)
        active = try container.decodeIfPresent(URL.self, forKey: .active)
        isFullScreen = try container.decodeIfPresent(Bool.self, forKey: .isFullScreen) ?? false
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(projects, forKey: .projects)
        try container.encodeIfPresent(active, forKey: .active)
        if isFullScreen {
            try container.encode(isFullScreen, forKey: .isFullScreen)
        }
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
