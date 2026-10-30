/// What a project window gets when it asks `WorkspaceRegistry` for its project's workspace.
enum WorkspaceClaim {
    /// The window shows the project: this is its workspace.
    case owner(WorkspaceViewModel)
    /// Another window already shows this project (canonical folder): this window must close, so a project never
    /// has two windows.
    case shownElsewhere
}
