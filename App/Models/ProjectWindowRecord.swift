import Foundation

/// One project window as it is persisted (`AppSettings.projectWindows`): its id, its projects (canonical folder URLs,
/// in rail order), the active one, which the window shows, whether it was in macOS full screen (MAXRESTORE) and its
/// frame outside full screen (STATEFIX).
struct ProjectWindowRecord: Codable, Sendable, Equatable {
    let id: ProjectWindowID
    var projects: [URL]
    /// One of `projects`; `nil` only while `projects` is empty.
    var active: URL?
    /// The window is in full screen: set when it enters, cleared when the user leaves it; a restored window enters it
    /// again (`FullScreenRestorer`). Stored only when `true`, so records of earlier builds read as `false`.
    var isFullScreen: Bool
    /// The window's frame the last time it was moved or resized outside full screen (`WindowFrameRecorder`); `nil`
    /// until then, and in records of earlier builds. A restored window opens there (`WindowFrame.placed`).
    var frame: WindowFrame?

    /// `active` falls back to the first project when it is not one of `projects`.
    init(
        id: ProjectWindowID = ProjectWindowID(), projects: [URL], active: URL? = nil, isFullScreen: Bool = false,
        frame: WindowFrame? = nil
    ) {
        self.id = id
        self.projects = projects
        self.active = active.flatMap { projects.contains($0) ? $0 : nil } ?? projects.first
        self.isFullScreen = isFullScreen
        self.frame = frame
    }

    private enum CodingKeys: String, CodingKey {
        case id, projects, active, isFullScreen, frame
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(ProjectWindowID.self, forKey: .id)
        projects = try container.decode([URL].self, forKey: .projects)
        active = try container.decodeIfPresent(URL.self, forKey: .active)
        isFullScreen = try container.decodeIfPresent(Bool.self, forKey: .isFullScreen) ?? false
        frame = try? container.decodeIfPresent(WindowFrame.self, forKey: .frame) // A damaged frame: placed anew.
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(projects, forKey: .projects)
        try container.encodeIfPresent(active, forKey: .active)
        if isFullScreen {
            try container.encode(isFullScreen, forKey: .isFullScreen)
        }
        try container.encodeIfPresent(frame, forKey: .frame)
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
