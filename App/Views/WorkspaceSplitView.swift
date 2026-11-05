import SwiftUI

/// Three resizable panes: a full-height sidebar on the left, the main area above the bottom panel on the right.
///
/// The sidebar column is a `NavigationSplitView` sidebar, so it runs from the top window edge (under the traffic
/// lights) to the bottom; the right column also starts at the top edge (no title band, see `WindowChromeModifier`).
/// Its width starts at the stored width, is limited to the `Layout` min/max, and every divider move is reported to
/// `layout`. The right column is `MainBottomSplitView`.
///
/// The sidebar column is shown exactly while `toolWindows` shows a sidebar tool window (Files, Changes, Search):
/// hidden, it is collapsed (`.detailOnly`, no column and no divider) and the right column takes the window's width.
/// It changes only with the tool windows (a drag that would collapse it is undone, as before), without animation,
/// and widths are reported only while it is shown, so collapsing never stores a width. A leading column drawn inside
/// the sidebar column (the project rail, `sidebarLeadingWidth`) is collapsed with it. When that leading width changes
/// (rail expanded / collapsed), the divider is moved so the sidebar keeps its stored width
/// (`SplitViewDividerPositioner`); moving it while the column is collapsed does not open the column, and the column
/// opens at that width when shown.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: View {
    let layout: WorkspaceLayoutViewModel
    let toolWindows: ToolWindowsViewModel
    let sidebar: Sidebar
    let main: Main
    let bottom: Bottom
    /// Width of a column drawn before the sidebar inside the sidebar column (the project rail): added to the
    /// column's limits and left out of the reported sidebar width, so the sidebar keeps its own size and minimum.
    let sidebarLeadingWidth: Double

    /// Width the sidebar column opens with; read when built and again before it is shown after being hidden, so
    /// later reports do not feed back into the column.
    @State private var initialSidebarWidth: Double
    @State private var columnVisibility: NavigationSplitViewVisibility
    /// The column width asked of the split view after a `sidebarLeadingWidth` change (`SplitViewDividerPositioner`).
    @State private var columnWidthRequest: Double?
    /// A request that did not fit (the window was still too narrow, e.g. while it widens to its new minimum width):
    /// asked once more at the split view's next width change (`isRetryingColumnWidth`), then dropped.
    @State private var deferredColumnWidth: Double?
    @State private var isRetryingColumnWidth = false
    /// The project rail (when the window has one): its logger serves the divider positioner.
    @Environment(\.projectRail) private var projectRail

    init(
        layout: WorkspaceLayoutViewModel,
        toolWindows: ToolWindowsViewModel,
        sidebarLeadingWidth: Double = 0,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder main: () -> Main,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.layout = layout
        self.toolWindows = toolWindows
        self.sidebar = sidebar()
        self.main = main()
        self.bottom = bottom()
        self.sidebarLeadingWidth = sidebarLeadingWidth
        _initialSidebarWidth = State(initialValue: layout.sidebarWidth)
        _columnVisibility = State(initialValue: Self.visibility(sidebarShown: toolWindows.isSidebarVisible))
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { width in
                    if toolWindows.isSidebarVisible {
                        layout.sidebarDidResize(to: width - sidebarLeadingWidth)
                    }
                })
                .background { dividerPositioner }
                // Split-view behavior, not title-bar styling: SwiftUI honours this only inside the sidebar column
                // (applied in `WindowChromeModifier` the toggle still shows).
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(
                    min: Layout.sidebarMinWidth + sidebarLeadingWidth,
                    ideal: initialSidebarWidth + sidebarLeadingWidth,
                    max: Layout.sidebarMaxWidth + sidebarLeadingWidth
                )
        } detail: {
            detailColumn
        }
        .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { _ in
            retryDeferredColumnWidth()
        })
        .onChange(of: sidebarLeadingWidth) { _, leadingWidth in
            deferredColumnWidth = nil
            isRetryingColumnWidth = false
            // `sidebarWidth` is already within the sidebar's limits, so the sum is within the column's.
            columnWidthRequest = layout.sidebarWidth + leadingWidth // The sidebar keeps the user's width.
        }
        .onChange(of: toolWindows.isSidebarVisible) { _, shown in
            if shown {
                initialSidebarWidth = layout.sidebarWidth
            }
            apply(sidebarShown: shown)
        }
        .onChange(of: columnVisibility) { _, _ in
            apply(sidebarShown: toolWindows.isSidebarVisible) // Only the tool windows show or hide the column.
        }
    }

    private var detailColumn: some View {
        MainBottomSplitView(
            layout: layout, isBottomVisible: toolWindows.isTerminalVisible, main: main, bottom: bottom
        )
        // No title band: the right column starts at the window's top edge; the main content's top row sits
        // there (`WorkspaceView`: the editor tab strip, or a window-drag strip while no tab is open).
        .ignoresSafeArea(edges: .top)
        .navigationSplitViewColumnWidth(min: Layout.mainAreaMinWidth, ideal: Layout.mainAreaMinWidth)
    }

    private func apply(sidebarShown: Bool) {
        let wanted = Self.visibility(sidebarShown: sidebarShown)
        guard columnVisibility != wanted else {
            return
        }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            columnVisibility = wanted
        }
    }

    private static func visibility(sidebarShown: Bool) -> NavigationSplitViewVisibility {
        sidebarShown ? .all : .detailOnly
    }

    /// The split view returns the column to its last user-set width when its limits change (it ignores a new ideal
    /// width), which would change the sidebar's share; this moves the divider so the sidebar keeps its stored width
    /// beside the new leading width (brief 28b fix round 2).
    private var dividerPositioner: some View {
        SplitViewDividerPositioner(
            position: columnWidthRequest,
            trailingMinimum: Layout.mainAreaMinWidth,
            logger: projectRail?.logger,
            onApplied: columnWidthRequestApplied
        )
        .frame(width: 0, height: 0)
    }

    private func columnWidthRequestApplied(fitted: Bool) {
        if !fitted, !isRetryingColumnWidth {
            deferredColumnWidth = columnWidthRequest
        }
        isRetryingColumnWidth = false
        columnWidthRequest = nil
    }

    private func retryDeferredColumnWidth() {
        guard let deferredColumnWidth else {
            return
        }
        self.deferredColumnWidth = nil
        isRetryingColumnWidth = true
        columnWidthRequest = deferredColumnWidth
    }
}
