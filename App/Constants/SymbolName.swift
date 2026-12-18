/// SF Symbol names used by the views (identifiers, not user-facing text).
enum SymbolName {
    /// Empty state of the bottom panel (terminal).
    static let terminal = "terminal"
    /// The glyph of a terminal tab in the editor area's strip (TERMTAB), before its state mark.
    static let editorTerminalTab = "terminal"
    /// Icon of the error banner.
    static let error = "exclamationmark.triangle.fill"
    /// Icon of the dismiss button.
    static let dismiss = "xmark"
    /// A folder: the empty tree and the stand-in while a real folder icon loads.
    static let folder = "folder"
    /// Button that opens a new terminal tab.
    static let newTab = "plus"
    /// The terminal header's Maximize Terminal button while the layout is normal.
    static let maximizeTerminal = "arrow.up.left.and.arrow.down.right"
    /// The same button while the terminal is maximized (Restore Layout).
    static let restoreLayout = "arrow.down.right.and.arrow.up.left"
    /// Show Terminals as Tabs (the panel header): a window whose top band is filled, the terminals up in the strip.
    static let terminalsAsTabs = "rectangle.topthird.inset.filled"
    /// Show Terminals in Panel (the editor strip): a window whose bottom band is filled, the terminals in the panel.
    static let terminalsInPanel = "rectangle.bottomthird.inset.filled"
    /// The terminal panel's toggle (the editor strip, split layout): a window with its bottom panel filled.
    static let terminalPanel = "square.bottomthird.inset.filled"
    /// Hide Terminal (the panel header): a chevron down, collapse the panel. Not an arrow down to a line, which reads
    /// as Download; not a minus, which beside "+" reads as Remove Tab; not a panel rectangle, as Terminals as Tabs is
    /// one.
    static let hideTerminal = "chevron.down"
    /// A terminal tab whose bell rang while the tab was not in view.
    static let terminalBell = "bell.fill"
    /// A terminal tab whose password prompt has secure input on (FR-TERM-88).
    static let terminalSecureInput = "lock.fill"
    /// A terminal tab whose shell has ended (tab marker and exit bar).
    static let exited = "stop.circle"
    /// The mark before a failed command's "exit N" in Command History (UX2-09).
    static let commandFailed = "xmark.circle.fill"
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
    /// A branch: the branch button, the popup's field and rows.
    static let branch = "arrow.triangle.branch"
    /// A clean repository in the git panel.
    static let clean = "checkmark.circle"
    /// Detached HEAD on the branch button.
    static let detachedHead = "smallcircle.filled.circle"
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
    /// The Settings window's Editor tab.
    static let settingsEditor = "text.alignleft"
    /// The Settings window's Appearance tab.
    static let settingsAppearance = "paintpalette"
    /// The Settings window's Terminal tab.
    static let settingsTerminal = "terminal"
    /// The Settings window's Shell tab: a prompt ("›" in a box), not the Terminal tab's window glyph.
    static let settingsShell = "greaterthan.square"
    /// The Settings window's Keymap tab.
    static let settingsKeymap = "keyboard"
    /// The Quick Open field and the Find in Files query field.
    static let search = "magnifyingglass"
    /// The Recent Files field.
    static let recentFiles = "clock.arrow.circlepath"
    /// The Command History field (FR-TERM-21).
    static let commandHistory = "terminal"
    /// The note over the Command History list (recording off, shell integration off…).
    static let commandHistoryNote = "info.circle"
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
