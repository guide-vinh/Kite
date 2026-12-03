import Foundation

/// The Coordinator dashboard's Start Supervisor (HUBV2): New AI Session in a project of `projects.md`, opening the
/// project first when it is not open (validated and placed as Open Folder… does), under the session name and with the
/// agent `projects.md` lists (`HubSupervisorLaunch`). The session starts as soon as the project's workspace exists: at
/// once when it is open, otherwise when the registry creates it (`workspaceCreated(_:)`). The user's click is the only
/// trigger; nothing starts on its own.
@MainActor
final class HubSupervisorStarter {
    struct Dependencies {
        /// The validated project of a folder (recorded in the recents), or `nil` after its error was shown.
        var open: @MainActor (URL) async -> URL?
        /// Shows the project in a window (`ProjectWindowRouter.placeFromSystem`).
        var place: @MainActor (URL) -> Void
        /// Starts New AI Session in the open project's workspace (`project`) once its environment is ready, as
        /// `launch` says; `false` while it has no workspace.
        var startSession: @MainActor (_ project: URL, _ launch: HubSupervisorLaunch) -> Bool
    }

    private let dependencies: Dependencies
    /// Projects opened for a start whose workspace did not exist yet, with what starts there.
    private(set) var pending: [URL: HubSupervisorLaunch] = [:]

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    func start(_ launch: HubSupervisorLaunch) async {
        guard let project = await dependencies.open(launch.folder) else {
            return // The error is shown.
        }
        dependencies.place(project)
        if !dependencies.startSession(project, launch) {
            pending[project] = launch
        }
    }

    /// The registry made the workspace of `url`: a pending start runs there.
    func workspaceCreated(_ url: URL) {
        guard let launch = pending.removeValue(forKey: url) else {
            return
        }
        _ = dependencies.startSession(url, launch)
    }
}
