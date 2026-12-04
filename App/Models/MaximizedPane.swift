/// Which pane a project window's maximize shows alone (`ToolWindowsViewModel+Maximize`): the terminal panel (Maximize
/// Terminal, brief 42 A) or the editor area while its active tab is a terminal (TERMTAB, live0110 item 6). Both keep
/// the replaced layout in the same `TerminalMaximizeSnapshot` and restore it with the same toggle.
enum MaximizedPane: Sendable, Equatable {
    case terminal
    case editor
}
