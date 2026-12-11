/// Every user action that has a keyboard shortcut in at least one keymap preset (`ShortcutRegistry`). The order is
/// the order of Settings → Keymap.
enum ShortcutAction: CaseIterable, Sendable {
    /// File > Open Folder…
    case openFolder
    /// File > Open File… (`ProjectCommands`, FR-PRJ-11): files only, several at once; each opens in a permanent tab of
    /// the project that holds it, else of the current window's active project, else of its folder opened as a project.
    case openFile
    /// File > New Terminal Tab (`TerminalCommands`).
    case newTerminalTab
    /// File > New AI Session (`TerminalCommands`): a new terminal tab in the project root that starts the AI
    /// command-line tool (`TerminalTabsViewModel+AISession`).
    case newAISession
    /// File > Resume AI Session… (`TerminalCommands`, G4, FR-TERM-95): types the agent's session picker
    /// (`claude --resume`, `codex resume`) in the selected tab once its shell is idle (`TerminalTabsViewModel+Resume`).
    case resumeAISession
    /// File > Resume All AI Sessions (`TerminalCommands`, AUTORESUME): types every Resume offer's line in the key
    /// window's terminal, tab after tab (`TerminalTabsViewModel+UpdateResume`).
    case resumeAllAISessions
    /// File > Send to Coordinator… (`TerminalCommands`, G9): the selected agent tab's facts as a handoff file in the
    /// hub, and a pointer line typed (not sent) at the coordinator's prompt (`HubHandoffViewModel`).
    case sendToCoordinator
    /// File > New AI Session in New Worktree… (`TerminalCommands`, G5): a branch with its own worktree in the sibling
    /// folder, opened as a project with an AI tab running there (`WorktreeSessionLauncher`).
    case newAISessionInWorktree
    /// File > Command History… (`TerminalCommands`, FR-TERM-21): the key project window's card of the commands run in
    /// its terminals; Return puts one at the active tab's prompt without running it.
    case showCommandHistory
    /// The single ⌘W item: closes the current terminal tab while the terminal has keyboard focus, the active editor
    /// tab while an editor has focus or the keyboard is outside both, otherwise the window (see `CloseCommandRouter`
    /// and `TerminalCommands`).
    case closeTerminalTab
    /// File > Reopen Closed Tab (`CloseCommands`, REOPENTAB): the last tab closed in the key window's project, a file
    /// or a terminal, comes back (`WorkspaceViewModel+ReopenClosedTab`).
    case reopenClosedTab
    /// Rename… of the selected file tree row, handled ONLY by the tree list while it has focus (never a menu key
    /// equivalent, which would take the key from the terminal). See `FileTreeView`.
    case renameItem
    /// File > Move to Trash (`FileCommands`): enabled only while the file tree has focus and a row is selected
    /// (`TrashCommandRouter`); always asks for confirmation.
    case moveToTrash
    /// The second Move to Trash key (⌫ alone, JetBrains): handled only by the focused tree list (`onKeyPress`),
    /// never a menu key equivalent (it would take ⌫ from the editor and the terminal).
    case moveToTrashAlternate
    /// File > Save (`EditorCommands`): writes the editor's open document; disabled unless it has unsaved changes and
    /// is writable.
    case save
    /// Edit > Find… (`EditorCommands`): shows the find bar of the focused editor (`TextFinderCommand`).
    case find
    /// Edit > Replace… (`EditorCommands`): the focused editor's find bar in replace mode; disabled for read-only files.
    case replace
    /// Edit > Find Next (`EditorCommands`): the next match of the focused editor's find string.
    case findNext
    /// Edit > Find Previous (`EditorCommands`): the previous match of the focused editor's find string.
    case findPrevious
    /// Edit > Use Selection for Find (`EditorCommands`): the focused editor's selection becomes the find string.
    case useSelectionForFind
    /// File > Recent Files… (`SearchCommands`): the open editor tabs, most recently used first (the previous tab
    /// first).
    case recentFiles
    /// Edit > Go to Line… (`EditorLineCommands`): moves the focused editor's caret to a typed `N` or `N:C`.
    case goToLine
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
    /// Go to File: File > Open Quickly… (`SearchCommands`) shows the Quick Open card of the key project window.
    case quickOpen
    /// Edit > Find in Files… (`SearchCommands`): opens the Find in Files popup with its query field focused.
    case findInFiles
    /// Find Action: Search Everywhere on its Actions tab (menu item and behaviour: round C).
    case findAction
    /// View > Tool Windows > Files (`ToolWindowCommands`): shows and focuses the file tree, or hides it when focused.
    case showFilesToolWindow
    /// View > Tool Windows > Changes (`ToolWindowCommands`): shows and focuses the Changes list, or hides it.
    case showChangesToolWindow
    /// The second Changes key (⌘9, IntelliJ's Git tool window): a hidden AppKit item next to Changes
    /// (`ChangesToolWindowAlias`).
    case showChangesToolWindowAlternate
    /// View > Tool Windows > Run (`ToolWindowCommands`, step 47): shows and focuses the Run segment (the project's
    /// tasks and the last run's problems), or hides it.
    case showRunToolWindow
    /// View > Tool Windows > Search (`ToolWindowCommands`, a plain item since step 25 round C2): opens the Find in
    /// Files popup with its query focused, like `findInFiles`.
    case showSearchToolWindow
    /// View > Tool Windows > Terminal (`ToolWindowCommands`): shows and focuses the terminal panel, or hides it.
    case showTerminalToolWindow
    /// View > Tool Windows > Maximize Terminal (`ToolWindowCommands`): the terminal takes the whole content area of the
    /// project window, or the layout it replaced comes back (`ToolWindowsViewModel+Maximize`).
    case toggleMaximizeTerminal
    /// View > Previous Prompt / Next Prompt (`TerminalBlockCommands`, FR-TERM-22): the focused terminal scrolls the
    /// prompt above / below its top row to the top. `.terminal` context: enabled only while a terminal has focus.
    case jumpToPreviousPrompt
    case jumpToNextPrompt
    /// View > Previous Agent Turn / Next Agent Turn (`TerminalBlockCommands`, G7, FR-TERM-104): the focused terminal
    /// scrolls to the prompt submitted to Claude Code or Codex above / below and briefly marks its row. `.terminal`
    /// context; disabled on a session without agent-turn marks (`TerminalAgentTurnAvailability`).
    case jumpToPreviousAgentTurn
    case jumpToNextAgentTurn
    /// View > Scroll Page Up / Scroll Page Down / Scroll to Top / Scroll to Bottom (`TerminalBlockCommands`, KX-03):
    /// the focused terminal's view pages through its scrollback or goes back to live; nothing reaches the program.
    /// `.terminal` context; disabled while the alternate screen is shown (`TerminalScrollbackAvailability`).
    case scrollbackPageUp
    case scrollbackPageDown
    case scrollbackTop
    case scrollbackBottom
    /// Edit > Clear Terminal (`TerminalBlockCommands`, FR-TERM-27): the focused terminal's scrollback and screen are
    /// cleared, its prompt line kept. `.terminal` context.
    case clearTerminal
    /// Edit > Copy Clean (`TerminalBlockCommands`, step 50 A11, FR-TERM-70): the focused terminal's selection without
    /// box borders, agent markers and trailing spaces. `.terminal` context; plain ⌘C is unchanged.
    case copyClean
    /// View > Open Last Image in Terminal Output (`TerminalBlockCommands`, G11, FR-TERM-102): the newest image path
    /// the focused terminal tab printed, in Kite's image viewer. `.terminal` context.
    case openLastTerminalImage
    /// View > Toggle Chat (`ChatCommands`, CHATVIEW): the selected terminal tab's Chat, beside the terminal or in its
    /// place (Settings); only on a tab running Claude Code, or to close an open Chat. `.global`: it acts from the
    /// terminal, the editor and with Chat shown in place of the terminal.
    case toggleChat
    /// File > Move Terminal Tab to Editor Area / to Panel (`TerminalCommands`, TERMTAB): the acting terminal tab
    /// (`TerminalTabsViewModel.actingTabID`) moves between the panel and the editor area, keeping its session.
    /// `.global`: the terminal declines every key equivalent, so it reaches the menu.
    case moveTerminalTab
    /// Window > Split Right / Move Tab to Other Pane (`EditorPaneCommands`, SPLIT): the active editor tab goes to the
    /// other pane of the editor area (`EditorTabsViewModel+Panes`).
    case splitEditorTab
    /// Window > Focus Left Pane (`EditorPaneCommands`, SPLIT): the left pane's tab takes the keyboard.
    case focusLeftEditorPane
    /// Window > Focus Right Pane (`EditorPaneCommands`, SPLIT): the right pane's tab takes the keyboard.
    case focusRightEditorPane
    /// View > Bigger (`ViewCommands`): the focused code font (terminal or editor; both otherwise) one step larger.
    case codeFontBigger
    /// The second Bigger key (⌘= in Kite classic, no Shift needed on layouts where + is Shift-=): a menu item has one
    /// key equivalent, so a hidden AppKit item next to Bigger carries it (`CodeFontBiggerAlias`).
    case codeFontBiggerAlternate
    /// View > Smaller (`ViewCommands`): the focused code font (terminal or editor; both otherwise) one step smaller.
    case codeFontSmaller
    /// View > Actual Size (`ViewCommands`): the focused code font (or both) back to its own default size.
    case codeFontActualSize
    /// View > Markdown Preview (`PreviewCommands`): the active Markdown tab's preview on or off.
    case markdownPreview
    /// Edit > Delete Line (`EditorLineCommands`, no key equivalent): its key is an editor key command of the focused
    /// editor (`EditorLineKeyCommands`), so it can share ⌘⌫ with the tree's Move to Trash.
    case deleteLine
    /// Edit > Toggle Line Comment (`EditorLineCommands`).
    case toggleLineComment
    /// Edit > Duplicate Line or Selection (`EditorLineCommands`).
    case duplicateLine
    /// Edit > Move Line Up (`EditorLineCommands`).
    case moveLineUp
    /// Edit > Move Line Down (`EditorLineCommands`).
    case moveLineDown
    /// Edit > Select Next Occurrence (`EditorLineCommands`): the word at the caret, then each next occurrence of the
    /// selection as another caret (multiple carets, step 44 item 4).
    case selectNextOccurrence
    /// View > Fold (`EditorFoldCommands`): folds the region at the focused editor's caret (step 44 item 5).
    case foldRegion
    /// View > Unfold (`EditorFoldCommands`): unfolds the folds on the focused editor's caret line.
    case unfoldRegion
    /// View > Fold All (`EditorFoldCommands`): folds every region of the focused editor.
    case foldAll
    /// View > Unfold All (`EditorFoldCommands`): unfolds every fold of the focused editor.
    case unfoldAll
    /// Git > Branches… (`GitCommands`): toggles the branch popup of the key project window.
    case branches
    /// Git > Stage All (`GitCommands`): enabled only while the Changes list has focus.
    case stageAll
    /// Git > Unstage All (`GitCommands`): enabled only while the Changes list has focus.
    case unstageAll
    /// Commits from the commit area: ⌘↩ with focus in the message field or the Changes list. Never a menu key
    /// equivalent, which would take the key from the editor, the terminal and the cards (`ShortcutKeyCatcher`).
    case commit
    /// The next / previous hunk of the focused diff (`DiffKeyCommands`). Never a menu key equivalent: ⌥↓ and ⌥↑ stay
    /// the
    /// editor's and the terminal's everywhere else.
    case nextDiffHunk
    case previousDiffHunk
    /// Stage or Unstage the focused diff's current hunk (`DiffKeyCommands`, HUNKS), whichever its side offers. Never a
    /// menu key equivalent, like the hunk navigation keys.
    case stageHunk
    /// Discard… the focused diff's current hunk: asks first (`GitHunkDiscardRequest`).
    case discardHunk
    /// Git > Review Session Changes (`GitCommands`, G2, FR-GIT-25): the Changes tool window on "This session".
    case reviewSessionChanges
    /// Window > Coordinator (`ProjectRailCommands`, step 52): opens the coordinator hub's project and its coordinator
    /// tab (`CoordinatorLauncher`); enabled also without a project window.
    case openCoordinator
    /// Window > Coordinator Dashboard (`ProjectRailCommands`, HUBV2): shows or hides the dashboard beside the terminal of
    /// the hub's window (`HubDashboardViewModel`); enabled only there.
    case toggleCoordinatorDashboard
    /// Window > AI Sessions (`SessionsBoardCommands`, G3, FR-TERM-91): opens the sessions board's card in the key
    /// project window, or closes it.
    case showSessionsBoard
    /// Window > Next Session That Needs You (`SessionsBoardCommands`, G3, FR-TERM-92): jumps to the next waiting AI
    /// session, oldest first, across every open project (`SessionsBoardViewModel.nextNeedingYou()`).
    case nextSessionNeedingYou
    /// Window > Switch Project… (`ProjectRailCommands`): the project quick switcher card; again closes it.
    case switchProject
    /// Window > Next Project / Previous Project (`ProjectRailCommands`, CMDBACKTICK): the project after / before the
    /// current one in rail order, wrapping around (`ProjectCycleDirection`); disabled with fewer than two projects.
    case nextProject
    case previousProject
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
