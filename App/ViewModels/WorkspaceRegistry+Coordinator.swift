import Foundation

/// The coordinator's hub among the open projects (HUBICON): the icon and Send to Coordinator… use the stored hub
/// folder's workspace, never just any workspace that has a coordinator tab (the hub used before may still run one).
extension WorkspaceRegistry {
    /// The open workspace of the hub folder `hub` (symlinks resolved, `CoordinatorFolderResolver`); `nil`: not open.
    func openWorkspace(ofHub hub: URL) -> WorkspaceViewModel? {
        openWorkspaces.first { CoordinatorHub.isSameFolder($0.project.url, hub) }
    }

    /// What the rail's Coordinator tile shows for the hub folder `hub`.
    func coordinatorTileState(ofHub hub: URL) -> CoordinatorTileState {
        openWorkspace(ofHub: hub)?.terminal.coordinatorTileState ?? .none
    }
}
