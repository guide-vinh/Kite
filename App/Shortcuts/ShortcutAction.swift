/// Every user action that has a keyboard shortcut.
enum ShortcutAction: CaseIterable, Sendable {
    /// File > Open Folder…
    case openFolder
    /// File > New Terminal Tab (`TerminalCommands`).
    case newTerminalTab
    /// The single ⌘W item: closes the current terminal tab while the terminal has keyboard focus, the active editor
    /// tab while an editor has keyboard focus, otherwise the window (see `CloseCommandRouter` and `TerminalCommands`).
    case closeTerminalTab
    /// Rename… of the selected file tree row: Return, handled ONLY by the tree list while it has focus (never a menu
    /// key equivalent, which would take Return from the terminal). See `FileTreeView`.
    case renameItem
    /// File > Move to Trash (`FileCommands`): enabled only while the file tree has focus and a row is selected
    /// (`TrashCommandRouter`); always asks for confirmation.
    case moveToTrash
    /// File > Save (`EditorCommands`): writes the editor's open document; disabled unless it has unsaved changes and
    /// is writable.
    case save
    /// Edit > Find… (`EditorCommands`): shows the find bar of the focused editor (`TextFinderCommand`).
    case find
    /// Edit > Find Next (`EditorCommands`): the next match of the focused editor's find string.
    case findNext
    /// Edit > Find Previous (`EditorCommands`): the previous match of the focused editor's find string.
    case findPrevious
    /// Edit > Use Selection for Find (`EditorCommands`): the focused editor's selection becomes the find string.
    case useSelectionForFind
    /// Window > Show Next Tab (`EditorTabCommands`): the next editor tab; enabled only while an editor has focus.
    case selectNextTab
    /// Window > Show Previous Tab (`EditorTabCommands`): the previous editor tab; enabled only while an editor has
    /// focus.
    case selectPreviousTab
    /// ⌃Tab, the second Show Next Tab key: a menu item has one key equivalent, so the focused editor handles it
    /// itself (`EditorKeyCommand`, see `EditorTabKeyCommands`). Never a menu key equivalent.
    case selectNextTabAlternate
    /// ⌃⇧Tab, the second Show Previous Tab key, handled by the focused editor like `selectNextTabAlternate`.
    case selectPreviousTabAlternate
    /// File > Open Quickly… (`SearchCommands`): shows the Quick Open card of the key project window.
    case quickOpen
    /// Edit > Find in Files… (`SearchCommands`): shows the sidebar's Search segment and focuses its query field.
    case findInFiles
    /// View > Bigger (`ViewCommands`): the editor and terminal code fonts one step larger.
    case codeFontBigger
    /// ⌘=, the second Bigger key (no Shift needed on layouts where + is Shift-=): a menu item has one key
    /// equivalent, so a hidden AppKit item next to Bigger carries it (`CodeFontBiggerAlias`).
    case codeFontBiggerAlternate
    /// View > Smaller (`ViewCommands`): the editor and terminal code fonts one step smaller.
    case codeFontSmaller
    /// View > Actual Size (`ViewCommands`): each code font back to its own default size.
    case codeFontActualSize
    /// Window > Go to Project 1…8 (`ProjectRailCommands`): the project at that rail position.
    case goToProject1
    case goToProject2
    case goToProject3
    case goToProject4
    case goToProject5
    case goToProject6
    case goToProject7
    case goToProject8
    /// Window > Go to Project 9 (`ProjectRailCommands`): always the last project on the rail.
    case goToProject9
}
