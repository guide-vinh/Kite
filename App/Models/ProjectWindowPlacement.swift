/// Where `ProjectWindowRouter` put a project being opened.
enum ProjectWindowPlacement: Equatable, Sendable {
    /// The project is now the active project of this window, which has a view; it was brought forward.
    case shown(ProjectWindowID)
    /// This window must be opened (`openWindow(id:value:)`): a new window, or one whose record still waits for its
    /// view (launch restore).
    case openWindow(ProjectWindowID)

    var windowID: ProjectWindowID {
        switch self {
        case let .shown(id), let .openWindow(id): id
        }
    }
}
