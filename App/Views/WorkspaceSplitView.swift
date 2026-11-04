import SwiftUI

/// Three resizable panes: a full-height sidebar on the left, the main area above the bottom panel on the right.
///
/// The sidebar column is a `NavigationSplitView` sidebar, so it runs from the top window edge (under the traffic
/// lights) to the bottom; the right column also starts at the top edge (no title band, see `WindowChromeModifier`).
/// Its width starts at the stored width, is limited to the `Layout` min/max, and every divider move is reported to
/// `layout`. The sidebar cannot be collapsed (as before). The right column is `MainBottomSplitView`.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: View {
    let layout: WorkspaceLayoutViewModel
    let sidebar: Sidebar
    let main: Main
    let bottom: Bottom
    /// Width of a column drawn before the sidebar inside the sidebar column (the project rail): added to the
    /// column's limits and left out of the reported sidebar width, so the sidebar keeps its own size and minimum.
    let sidebarLeadingWidth: Double

    /// Width the sidebar column opens with; read once so later reports do not feed back into the column.
    @State private var initialSidebarWidth: Double
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    init(
        layout: WorkspaceLayoutViewModel,
        sidebarLeadingWidth: Double = 0,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder main: () -> Main,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.layout = layout
        self.sidebar = sidebar()
        self.main = main()
        self.bottom = bottom()
        self.sidebarLeadingWidth = sidebarLeadingWidth
        _initialSidebarWidth = State(initialValue: layout.sidebarWidth)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { width in
                    layout.sidebarDidResize(to: width - sidebarLeadingWidth)
                })
                // Split-view behavior, not title-bar styling: SwiftUI honours this only inside the sidebar column
                // (applied in `WindowChromeModifier` the toggle still shows). The sidebar cannot be collapsed.
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(
                    min: Layout.sidebarMinWidth + sidebarLeadingWidth,
                    ideal: initialSidebarWidth + sidebarLeadingWidth,
                    max: Layout.sidebarMaxWidth + sidebarLeadingWidth
                )
        } detail: {
            MainBottomSplitView(layout: layout, main: main, bottom: bottom)
                // No title band: the right column starts at the window's top edge; the main content's top row sits
                // there (`WorkspaceView`: the editor tab strip, or a window-drag strip while no tab is open).
                .ignoresSafeArea(edges: .top)
                .navigationSplitViewColumnWidth(min: Layout.mainAreaMinWidth, ideal: Layout.mainAreaMinWidth)
        }
        .onChange(of: columnVisibility) { _, visibility in
            if visibility != .all {
                columnVisibility = .all // The sidebar is always shown (no collapse), as with the old split view.
            }
        }
    }
}
