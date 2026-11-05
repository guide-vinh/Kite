import SwiftUI

/// Three resizable panes: a full-height sidebar on the left, the main area above the bottom panel on the right.
///
/// The sidebar column is a `NavigationSplitView` sidebar, so it runs from the top window edge (under the traffic
/// lights) to the bottom; the right column also starts at the top edge (no title band, see `WindowChromeModifier`).
/// Its width starts at the stored width, is limited to the `Layout` min/max, and every divider move is reported to
/// `layout`. The right column is `MainBottomSplitView`, two floating panels on the shell's glass
/// (`ShellGlassBackground`, drawn under the whole window).
///
/// The sidebar column is shown exactly while `toolWindows` shows a sidebar tool window (Files, Changes, Search):
/// hidden, it is collapsed (`.detailOnly`, no column and no divider) and the right column takes the split view's
/// width. It changes only with the tool windows (a drag that would collapse it is undone, as before), without
/// animation, and widths are reported only while it is shown, so collapsing never stores a width. The project rail is
/// not part of this view: it is the shell's own column before it (`ProjectRailSidebar`), so it stays visible when the
/// sidebar column is hidden, and its width never changes this view's column limits.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: View {
    let layout: WorkspaceLayoutViewModel
    let toolWindows: ToolWindowsViewModel
    let sidebar: Sidebar
    let main: Main
    let bottom: Bottom

    /// Width the sidebar column opens with; read when built and again before it is shown after being hidden, so
    /// later reports do not feed back into the column.
    @State private var initialSidebarWidth: Double
    @State private var columnVisibility: NavigationSplitViewVisibility

    init(
        layout: WorkspaceLayoutViewModel,
        toolWindows: ToolWindowsViewModel,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder main: () -> Main,
        @ViewBuilder bottom: () -> Bottom
    ) {
        self.layout = layout
        self.toolWindows = toolWindows
        self.sidebar = sidebar()
        self.main = main()
        self.bottom = bottom()
        _initialSidebarWidth = State(initialValue: layout.sidebarWidth)
        _columnVisibility = State(initialValue: Self.visibility(sidebarShown: toolWindows.isSidebarVisible))
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .background(SplitDividerHider()) // No system divider line on the shell (Floating Glass).
                .onGeometryChange(for: Double.self, of: { Double($0.size.width) }, action: { width in
                    if toolWindows.isSidebarVisible {
                        layout.sidebarDidResize(to: width)
                    }
                })
                // Split-view behavior, not title-bar styling: SwiftUI honours this only inside the sidebar column
                // (applied in `WindowChromeModifier` the toggle still shows).
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(
                    min: Layout.sidebarMinWidth,
                    ideal: initialSidebarWidth,
                    max: Layout.sidebarMaxWidth
                )
        } detail: {
            detailColumn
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
}
