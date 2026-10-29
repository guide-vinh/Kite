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
    /// Icon of a file in the file tree and the file details.
    static let file = "doc"
    /// Icon of a symbolic link in the file tree.
    static let symlink = "arrow.up.right.square"
    /// Icon of a package (e.g. `.app`) in the file tree.
    static let package = "shippingbox"
    /// Disclosure chevron of a collapsed folder.
    static let collapsed = "chevron.right"
    /// Disclosure chevron of an expanded folder.
    static let expanded = "chevron.down"
    /// The file tree's view options menu.
    static let viewOptions = "line.3.horizontal.decrease.circle"
    /// Empty state of the git panel when the folder is not a repository.
    static let notARepository = "folder.badge.questionmark"
    /// Empty state of the git panel when git status is not available.
    static let gitUnavailable = "exclamationmark.triangle"
    /// The branch name in the git panel header.
    static let branch = "arrow.triangle.branch"
    /// A clean repository in the git panel.
    static let clean = "checkmark.circle"
}
