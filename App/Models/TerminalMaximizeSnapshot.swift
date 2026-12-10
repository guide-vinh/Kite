/// The layout Maximize Terminal replaced in one project window (`ToolWindowsViewModel+Maximize`): restoring puts it
/// back exactly. The pane sizes are not here: maximizing never changes them (`WorkspaceLayoutViewModel` keeps them and
/// the split views report nothing while their panes are hidden).
struct TerminalMaximizeSnapshot: Sendable, Equatable {
    /// Whether the sidebar column (Files / Changes) was shown.
    let isSidebarVisible: Bool
    /// The sidebar segment it showed (kept while hidden too).
    let sidebarTab: SidebarTab
    /// Whether the Terminal tool window (the bottom panel) was shown.
    let isTerminalVisible: Bool
    /// The tool window that had keyboard focus; `nil`: the editor (or nothing, which restores to the editor and then
    /// the terminal).
    let focusOwner: ToolWindow?
    /// The pane shown alone: the terminal panel, or the editor area (its active tab a terminal).
    var pane: MaximizedPane = .terminal
}
