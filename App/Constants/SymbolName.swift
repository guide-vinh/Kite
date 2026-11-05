/// SF Symbol names used by the views (identifiers, not user-facing text).
enum SymbolName {
    /// Empty state of the bottom panel (terminal).
    static let terminal = "terminal"
    /// Icon of the error banner.
    static let error = "exclamationmark.triangle.fill"
    /// Icon of the dismiss button.
    static let dismiss = "xmark"
    /// A folder: the empty tree and the stand-in while a real folder icon loads.
    static let folder = "folder"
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
    static let notARepository = "arrow.triangle.branch"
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
    /// The Welcome recents card's menu (Clear Recent Projects).
    static let recentsMenu = "ellipsis"
    /// The glyph before the Welcome screen's "Open Folder…" title.
    static let openFolder = "folder"
    /// The warning badge on a missing recent project's folder icon.
    static let missingMarker = "exclamationmark.triangle"
    /// The editor header's Info button (Get Info popover).
    static let editorInfo = "info.circle"
    /// The editor header's read-only marker.
    static let readOnly = "lock"
    /// The editor header's "deleted on disk" marker.
    static let deletedOnDisk = "trash"
    /// The "This file changed on disk" banner.
    static let changedOnDisk = "arrow.triangle.2.circlepath"
    /// The notice of a file the editor does not show (binary, too large, not found).
    static let editorUnavailable = "doc.text.magnifyingglass"
    /// The Settings window's General tab.
    static let settingsGeneral = "slider.horizontal.3"
    /// The Settings window's Appearance tab.
    static let settingsAppearance = "paintpalette"
    /// The Settings window's Terminal tab.
    static let settingsTerminal = "terminal"
    /// The Settings window's Keymap tab.
    static let settingsKeymap = "keyboard"
    /// The Quick Open field and the Find in Files query field.
    static let search = "magnifyingglass"
    /// The Recent Files field.
    static let recentFiles = "clock.arrow.circlepath"
    /// The Go to Line field.
    static let goToLine = "arrow.right.to.line"
    /// A Search Everywhere action row (a main-menu item).
    static let searchEverywhereAction = "filemenu.and.selection"
    /// A Search Everywhere Settings row.
    static let searchEverywhereSetting = "gearshape"
    /// Search Everywhere's "Find in Files: <query>" row.
    static let searchEverywhereFindInFiles = "doc.text.magnifyingglass"
    /// Find in Files option: match case.
    static let matchCase = "textformat"
    /// Find in Files option: whole word.
    static let wholeWord = "text.word.spacing"
    /// Find in Files option: regular expression.
    static let regularExpression = "asterisk"
    /// Find in Files: the include / exclude fields' disclosure (collapsed).
    static let filtersCollapsed = "chevron.right"
    /// Find in Files popup: the glyph at the start of the filter line (spec §7 "Find filters").
    static let findFilterLine = "line.3.horizontal.decrease"
    /// Find in Files: the include / exclude fields' disclosure (expanded).
    static let filtersExpanded = "chevron.down"
    /// The editor panel's empty state (no file open; Floating Glass spec §7).
    static let editorEmpty = "doc.text"
    /// Find in Files: the empty state before a search.
    static let findInFilesEmpty = "doc.text.magnifyingglass"
}
