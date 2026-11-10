/// What a project window gets when it asks `WorkspaceRegistry` for the workspace of one of its projects.
enum WorkspaceClaim {
    /// The window holds the project: this is its workspace.
    case owner(WorkspaceViewModel)
    /// Another window already holds this project (canonical folder): this window drops it, so a project is never in
    /// two windows.
    case shownElsewhere
}
