/// SF Symbol names used by the views (identifiers, not user-facing text).
enum SymbolName {
    /// Empty state of the sidebar (file tree).
    static let sidebar = "sidebar.left"
    /// Empty state of the bottom panel (terminal).
    static let terminal = "terminal"
    /// Icon of the error banner.
    static let error = "exclamationmark.triangle.fill"
    /// Icon of the dismiss button.
    static let dismiss = "xmark"
    /// Icon of a recent project folder.
    static let folder = "folder"
    /// Icon of a recent project whose folder is missing.
    static let missingFolder = "questionmark.folder"
    /// Button that opens a new terminal tab.
    static let newTab = "plus"
    /// Restart action of a terminal tab whose shell has ended.
    static let restart = "arrow.clockwise"
    /// Icon of the notice shown when the login-shell environment could not be loaded.
    static let notice = "info.circle"
}
