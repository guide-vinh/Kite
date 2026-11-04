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
    /// The leading width the column last settled at. When `sidebarLeadingWidth` changes, the split view moves the
    /// column back to its last user-set width within the new limits (it ignores a new ideal width, and no SwiftUI API
    /// sets the width), so the sidebar's share changes. Until the column has settled no resize is reported: the stored
    /// sidebar width stays the user's and comes back on the next launch (brief 28b fix round 1).
    @State private var settledLeadingWidth: Double
    /// The column's width after the last divider move (or the first layout), and its current width.
    @State private var userColumnWidth: Double?
    @State private var columnWidth: Double?
    /// Width of the whole split view: the column cannot take more than this less the main area's minimum.
    @State private var splitWidth: Double?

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
        _settledLeadingWidth = State(initialValue: sidebarLeadingWidth)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: sidebarColumnDidResize)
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
        .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { width in
            splitWidth = width
            settleLeadingWidthIfAdopted()
        })
        .onChange(of: sidebarLeadingWidth) {
            settleLeadingWidthIfAdopted()
        }
        .onChange(of: columnVisibility) { _, visibility in
            if visibility != .all {
                columnVisibility = .all // The sidebar is always shown (no collapse), as with the old split view.
            }
        }
    }

    private func sidebarColumnDidResize(to width: Double) {
        columnWidth = width
        guard sidebarLeadingWidth == settledLeadingWidth else {
            settleLeadingWidthIfAdopted() // A move caused by the leading width change: not the user's.
            return
        }
        userColumnWidth = width
        layout.sidebarDidResize(to: width - sidebarLeadingWidth)
    }

    /// Ends a leading width change once the column is where the split view puts it (`adoptedColumnWidth`), or at once
    /// when that is not known yet.
    private func settleLeadingWidthIfAdopted() {
        guard sidebarLeadingWidth != settledLeadingWidth else {
            return
        }
        if let adopted = adoptedColumnWidth, let columnWidth,
           abs(columnWidth - adopted) >= Layout.paneSizeChangeThreshold
        {
            return // The column has not moved there yet.
        }
        settledLeadingWidth = sidebarLeadingWidth
    }

    /// The column's width after a leading width change: the last user-set width within the new limits and the room
    /// the main area leaves.
    private var adoptedColumnWidth: Double? {
        guard let userColumnWidth else {
            return nil
        }
        let limited = min(
            max(userColumnWidth, Layout.sidebarMinWidth + sidebarLeadingWidth),
            Layout.sidebarMaxWidth + sidebarLeadingWidth
        )
        guard let splitWidth else {
            return limited
        }
        return min(limited, splitWidth - Layout.mainAreaMinWidth)
    }
}
