/// A container of a project window that hosts views (ADR 2026-12-05 reveal-the-host-container): the editor area
/// (the main panel), the bottom terminal panel, or one segment of the sidebar column. A mode can hide each of them
/// (`ContainerReveal`): Maximize Terminal hides the editor area and the sidebar; the editor area's maximize hides
/// the panel and the sidebar; Tabs layout hides the panel whatever its shown state.
enum WindowContainer: Sendable, Equatable {
    case editorArea
    case terminalPanel
    case sidebar(SidebarTab)
}
