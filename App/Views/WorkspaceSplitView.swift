import SwiftUI

/// Three resizable panes: a full-height sidebar on the left, the main area above the bottom panel on the right.
///
/// The sidebar column is a `NavigationSplitView` sidebar, so it runs from the top window edge (under the traffic
/// lights) to the bottom; the right column also starts at the top edge (no title band, see `WindowChromeModifier`).
/// Its width starts at the stored width, is limited to the `Layout` min/max, and every divider move is reported to
/// `layout`. The sidebar cannot be collapsed (as before). The right column is `MainBottomSplitView`, two floating
/// panels on the shell's glass (`SidebarBackground`, drawn behind it). The project rail is not part of this view: it
/// is the shell's own column before it (`ProjectRailSidebar`), so it stays when the sidebar column is hidden.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: View {
    let layout: WorkspaceLayoutViewModel
    let sidebar: Sidebar
    let main: Main
    let bottom: Bottom

    /// Width the sidebar column opens with; read once so later reports do not feed back into the column.
    @State private var initialSidebarWidth: Double
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    init(
        layout: WorkspaceLayoutViewModel,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder main: () -> Main,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.layout = layout
        self.sidebar = sidebar()
        self.main = main()
        self.bottom = bottom()
        _initialSidebarWidth = State(initialValue: layout.sidebarWidth)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { width in
                    layout.sidebarDidResize(to: width)
                })
                // Split-view behavior, not title-bar styling: SwiftUI honours this only inside the sidebar column
                // (applied in `WindowChromeModifier` the toggle still shows). The sidebar cannot be collapsed.
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(
                    min: Layout.sidebarMinWidth,
                    ideal: initialSidebarWidth,
                    max: Layout.sidebarMaxWidth
                )
        } detail: {
            MainBottomSplitView(layout: layout, main: main, bottom: bottom)
                // No title band: the right column starts at the window's top edge; the main content's top row sits
                // there (`WorkspaceView`: the editor tab strip, or a window-drag strip while no tab is open).
                .ignoresSafeArea(edges: .top)
                .background {
                    SidebarBackground() // The shell's glass around and between the floating panels.
                        .ignoresSafeArea()
                }
                .navigationSplitViewColumnWidth(min: Layout.mainAreaMinWidth, ideal: Layout.mainAreaMinWidth)
        }
        .onChange(of: columnVisibility) { _, visibility in
            if visibility != .all {
                columnVisibility = .all // The sidebar is always shown (no collapse), as with the old split view.
            }
        }
    }
}
