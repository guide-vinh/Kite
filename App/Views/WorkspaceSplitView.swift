import SwiftUI

/// Three resizable panes: a full-height sidebar on the left, the main area above the bottom panel on the right.
///
/// Kite's own split views (`WorkspaceColumnsView`; Floating Glass piece E1 replaced `NavigationSplitView`): the
/// sidebar runs from the top window edge (under the traffic lights) to the bottom, and the right column also starts
/// at the top edge (no title band, see `WindowChromeModifier`). The sidebar opens at the stored width, is limited to
/// the `Layout` min/max, and every divider move is reported to `layout` (`WorkspaceColumnsCoordinator`). The right
/// column is two floating panels on the shell's glass (`ShellGlassBackground`, drawn once under the whole window; the
/// sidebar has no surface of its own, and no divider is drawn).
///
/// The sidebar is shown exactly while `toolWindows` shows a sidebar tool window (Files, Changes): hidden, it takes no
/// space and has no divider, and the main area takes the split view's width. It changes only with the tool windows
/// (a drag cannot collapse it), without animation, and widths are reported only while it is shown, so hiding it never
/// stores a width. The project rail is not part of this view: it is the shell's own column before it
/// (`ProjectRailSidebar`), so it stays visible when the sidebar is hidden, and its width never changes the stored
/// sidebar width.
///
/// Maximize Terminal (`toolWindows.isTerminalMaximized`) hides the main pane too, so the bottom panel takes the whole
/// split view; a double click on the main / bottom divider calls `onDividerDoubleClick` (the toggle). With
/// `hidesBottom` (the terminals shown as editor tabs, `TerminalLayoutMode.tabs`) the bottom panel is hidden whatever
/// the Terminal tool window's shown state, which is kept for the panel layout.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: View {
    let layout: WorkspaceLayoutViewModel
    let toolWindows: ToolWindowsViewModel
    var hidesBottom = false
    var onDividerDoubleClick: @MainActor () -> Void = {}
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let main: Main
    @ViewBuilder let bottom: Bottom

    var body: some View {
        WorkspaceColumnsView(
            layout: layout,
            isSidebarVisible: toolWindows.isSidebarVisible,
            isBottomVisible: toolWindows.isTerminalVisible && !hidesBottom,
            isMainVisible: !toolWindows.isTerminalMaximized,
            onDividerDoubleClick: onDividerDoubleClick,
            sidebar: sidebar,
            main: main,
            bottom: bottom
        )
        // No title band: both columns start at the window's top edge; the sidebar's header and the main content's top
        // row sit there (`SidebarView`, `WorkspaceView`).
        .ignoresSafeArea(edges: .top)
    }
}
