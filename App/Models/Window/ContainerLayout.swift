/// What a project window shows now: the inputs of `ContainerReveal`.
struct ContainerLayout: Sendable, Equatable {
    /// The pane shown alone (`ToolWindowsViewModel.maximizeSnapshot?.pane`); `nil` while nothing is maximized.
    var maximizedPane: MaximizedPane?
    var isSidebarVisible: Bool
    var sidebarTab: SidebarTab
    /// The Terminal tool window's shown state (kept while the terminals are editor tabs).
    var isTerminalVisible: Bool
    /// The project's terminals are editor tabs (`TerminalLayoutMode.tabs`): the panel is hidden.
    var showsTerminalsAsTabs: Bool
}
