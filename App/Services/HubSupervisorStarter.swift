import Foundation

/// The Coordinator dashboard's Start Supervisor (HUBV2): New AI Session in a project of `projects.md`, opening the
/// project first when it is not open (validated and placed as Open Folder… does). The session starts as soon as the
/// project's workspace exists: at once when it is open, otherwise when the registry creates it
/// (`workspaceCreated(_:)`). The user's click is the only trigger; nothing starts on its own.
@MainActor
final class HubSupervisorStarter {
    struct Dependencies {
        /// The validated project of a folder (recorded in the recents), or `nil` after its error was shown.
        var open: @MainActor (URL) async -> URL?
        /// Shows the project in a window (`ProjectWindowRouter.placeFromSystem`).
        var place: @MainActor (URL) -> Void
        /// Starts New AI Session in the open project's workspace once its environment is ready; `false` while it has
        /// no workspace.
        var startSession: @MainActor (URL) -> Bool
    }

    private let dependencies: Dependencies
    /// Projects opened for a start whose workspace did not exist yet.
    private(set) var pending: Set<URL> = []

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    func start(_ folder: URL) async {
        guard let project = await dependencies.open(folder) else {
            return // The error is shown.
        }
        dependencies.place(project)
        if !dependencies.startSession(project) {
            pending.insert(project)
        }
    }

    /// The registry made the workspace of `url`: a pending start runs there.
    func workspaceCreated(_ url: URL) {
        guard pending.remove(url) != nil else {
            return
        }
        _ = dependencies.startSession(url)
    }
}
