/// SF Symbol names used by the views (identifiers, not user-facing text).
enum SymbolName {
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
    /// A terminal tab whose shell has ended (tab marker and exit bar).
    static let exited = "stop.circle"
    /// Empty state of a terminal tab whose shell could not be started.
    static let terminalUnavailable = "exclamationmark.triangle"
    /// Restart action of a terminal tab whose shell has ended.
    static let restart = "arrow.clockwise"
    /// Icon of the notice shown when the login-shell environment could not be loaded.
    static let notice = "info.circle"
    /// Stand-in for a real file icon while it loads.
    static let file = "doc"
    /// Icon of a symbolic link in the file tree.
    static let symlink = "arrow.up.right.square"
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
    /// Detached HEAD in the git panel header.
    static let detachedHead = "smallcircle.filled.circle"
    /// Merge in progress (git panel operation banner).
    static let merging = "arrow.triangle.merge"
    /// Rebase in progress (git panel operation banner).
    static let rebasing = "arrow.triangle.2.circlepath"
    /// The "Folder not found" marker of a missing recent project.
    static let missingMarker = "exclamationmark.circle.fill"
}
