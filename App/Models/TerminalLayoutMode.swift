/// Where a project's terminals live (live0110, ADR 2026-12-04 terminal-layout-mode): in the bottom panel (`split`,
/// the default) or as tabs of the editor strip with the panel hidden (`tabs`). Per project, remembered across launches
/// (`AppSettings.terminalTabsLayoutProjects`); ⌃⌘T and the strips' buttons switch it, moving every terminal.
enum TerminalLayoutMode: Sendable, Equatable {
    case split
    case tabs
}
