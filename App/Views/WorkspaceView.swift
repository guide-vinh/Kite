import AppKit
import SwiftUI

/// The workspace of an open project, a Floating Glass shell: the project rail column (when the window has one,
/// `ProjectRailSidebar`, outside the split view so it never hides with the sidebar), then sidebar | main area over
/// bottom panel, the last two as floating panels (`WorkspaceSplitView`). Each tool window is shown or hidden by
/// `ToolWindowsViewModel`: with the sidebar hidden the main column takes the split view's full width (the rail stays)
/// and the tab band starts after the traffic lights; with the terminal hidden the main panel takes the full height.
/// The editor panel starts with its 40 pt tab band (Floating Glass spec §2): the editor tab chips while tabs are open
/// (empty band space drags the window), otherwise an empty window-drag strip; then the active tab's breadcrumb (path
/// bar). The error banner and the main area (`WorkspaceMainView`) follow directly under it; the main area gets only
/// the height left and clips taller content at its bottom, so the top row and the banners stay in the window at its
/// minimum size.
///
/// Maximize Terminal (`ToolWindowsViewModel+Maximize`) leaves the rail column, drawn collapsed, and the terminal panel:
/// the sidebar and the main panel are hidden, and the panel is placed as the main panel is with the sidebar hidden
/// (`SidebarHiddenMainLayout`: after the traffic lights). The rail's tiles show a bell in another project of the
/// window; only a window without a rail shows it as a bell button after the header's Restore button
/// (`\.terminalBellJump`, `TerminalBellJump.shown`).
///
/// The top row is drawn above the content below it (`zIndex`): that content's backgrounds (`.background(_:)` ignores
/// safe-area edges by default) reach up into the title-bar row, and as later stack children they would otherwise sit
/// on top there and take its hit tests, so the row's window-drag view (`WindowDragView`) would never get the click.
struct WorkspaceView<Banner: View>: View {
    let viewModel: WorkspaceViewModel
    /// Publishes the terminal to the menus (`\.terminalTabs`); off in a window's stack of projects, where only the
    /// shown project's slot publishes (`ProjectWindowSlot`, UX1-01).
    var publishesToMenus = true
    @ViewBuilder let banner: Banner
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    /// Read here and passed on: the main pane is hosted in its own `NSHostingView`.
    @Environment(\.showsPathBar) private var showsPathBar
    /// The traffic lights' row, as seen from the content after the rail column (`ProjectRailSidebar`).
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    /// Read here and passed on (the bottom pane is hosted on its own too): the maximized header's bell button.
    @Environment(\.terminalBellJump) private var bellJump
    /// The window's project rail: with the sidebar hidden, the panels start after the traffic lights when the rail
    /// would put them under the zoom button (`SidebarHiddenMainLayout`).
    @Environment(\.projectRail) private var projectRail

    var body: some View {
        ProjectRailSidebar(workspace: viewModel) {
            HubDashboardHost(project: viewModel.project.url) { // HUBV2: the hub's window only.
                splitView
                    .padding(.leading, sidebarHiddenLayout?.panelShift ?? 0)
            }
        }
        .background {
            ShellGlassBackground() // The one shell under the rail, the sidebar and the panels' gutters.
                .ignoresSafeArea()
        }
        .modifier(TerminalTabsPublisher(terminal: publishesToMenus ? viewModel.terminal : nil))
        // Whether the Terminal tool window is shown, for the bell's "in view" (`TerminalTabsViewModel+Bell`); never
        // while
        // the terminals are editor tabs (the panel is hidden then).
        .onChange(of: isTerminalPanelShown, initial: true) { _, isVisible in
            viewModel.terminal.setPanelShown(isVisible)
        }
        .task {
            await viewModel.start()
        }
        .onDisappear {
            viewModel.saveLayout()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.applicationDidBecomeActive()
        }
        // Teardown (terminal sessions, layout) runs when the window closes or the app quits: `ProjectWindowView`
        // through `WorkspaceRegistry`.
    }

    private var splitView: some View {
        WorkspaceSplitView(
            layout: viewModel.layout,
            toolWindows: viewModel.toolWindows,
            hidesBottom: viewModel.terminal.showsTerminalsAsTabs,
            onDividerDoubleClick: { [viewModel] in viewModel.toggleTerminalMaximized() }
        ) {
            if viewModel.toolWindows.isSidebarVisible {
                SidebarView(viewModel: viewModel)
            } else {
                Color.clear // Hidden: no list keeps keyboard focus in the collapsed column.
            }
        } main: {
            mainPanel
        } bottom: {
            terminalPanel
        }
    }

    /// The bottom panel is on screen: the Terminal tool window shown and the terminals not shown as editor tabs.
    private var isTerminalPanelShown: Bool {
        viewModel.toolWindows.isTerminalVisible && !viewModel.terminal.showsTerminalsAsTabs
    }

    /// The main panel: the tab band, the path bar, the banner and the main area.
    private var mainPanel: some View {
        VStack(spacing: 0) {
            topRow
                .zIndex(1) // Above the content backgrounds that extend into the row (see the type's comment).
            pathBar
            banner
            WorkspaceMainView(viewModel: viewModel)
                // [layout] step 24: the main area takes only the height left under the top row and the banner, even
                // when its content (Get Info, the project summary) is taller: that content is cut off at the bottom.
                // Without this the column overflowed the pane and, centred in it, pushed the tab strip and the banners
                // out of the window at the minimum window size. The mask ignores the safe area, so only the bottom
                // overflow is cut: the content's background still reaches up under the top row (as `.clipped()` would
                // not allow).
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
                .mask { Rectangle().ignoresSafeArea() }
        }
        .ignoresSafeArea(edges: .top)
        // Floating Glass: the main panel is one surface. The drag row (no tab open) is clear, so without this the
        // shell's glass showed through the panel's top row.
        .background(palette.contentBackground.ignoresSafeArea())
    }

    /// The bottom panel: the terminal, with its header's Maximize button (and, maximized, the bell button for another
    /// project of the window that rang).
    private var terminalPanel: some View {
        let isMaximized = viewModel.toolWindows.isTerminalMaximized
        return TerminalPanelView(
            viewModel: viewModel.terminal,
            focusRequest: viewModel.toolWindows.focusRequest(for: .terminal),
            takeFocusRequest: { [toolWindows = viewModel.toolWindows] in
                toolWindows.takeFocusRequest(for: .terminal)
            },
            maximize: TerminalMaximizeControl(
                isMaximized: isMaximized,
                toggle: { [viewModel] in viewModel.toggleTerminalMaximized() },
                bellJump: TerminalBellJump.shown(bellJump, isMaximized: isMaximized, windowHasRail: projectRail != nil),
                showAsTabs: { [viewModel] in viewModel.showTerminalsAsTabs() }
            ),
            headerLeadingInset: isMaximized ? topRowInset : 0,
            imageViewer: viewModel.imageViewer,
            chat: viewModel.chat,
            drag: TabStripDragHandler(workspace: viewModel)
        )
        // Where the Command History card sits (UX2-06).
        .background(WindowFrameProbe { [history = viewModel.commandHistory] in history.panelFrameProvider = $0 })
        // Maximized, the panel is the window's top row: its header sits beside the traffic lights, as the editor's
        // tab band does with the sidebar hidden, instead of under an empty title band.
        .ignoresSafeArea(edges: isMaximized ? .top : [])
    }

    /// The tab band, kept with no tab open too (Floating Glass spec §2: the empty editor keeps its band); its empty
    /// space is the window's drag area.
    private var topRow: some View {
        EditorTabBarView(
            viewModel: viewModel,
            height: scale.length(Layout.editorTabBandHeight),
            leadingInset: topRowInset
        )
    }

    /// The active tab's breadcrumb under the tab band, unless Settings > Appearance > Show path bar is off.
    @ViewBuilder private var pathBar: some View {
        if let tab = viewModel.editorTabs.activeTab, let diff = tab.diff {
            DiffHeaderView(viewModel: viewModel, tab: tab, diff: diff) // Holds the diff's controls: always shown.
        } else if showsPathBar, let tab = viewModel.editorTabs.activeTab, tab.isFile { // A terminal tab has no path.
            EditorBreadcrumbView(segments: Breadcrumb.segments(
                for: tab.url, projectRoot: viewModel.project.url, projectName: viewModel.projectName
            ))
        }
    }

    /// The traffic lights' width while the sidebar (whose top row holds them otherwise) is hidden and they sit over the
    /// main panel's top row (the maximized terminal's header too).
    private var topRowInset: CGFloat {
        sidebarHiddenLayout?.tabBandInset ?? 0
    }

    /// Where the panels and the tab band go while the sidebar is hidden; `nil` while it is shown.
    private var sidebarHiddenLayout: SidebarHiddenMainLayout? {
        guard !viewModel.toolWindows.isSidebarVisible else {
            return nil
        }
        // As `ProjectRailSidebar`: collapsed while a pane is maximized.
        let railColumn = projectRail?.columnWidth(
            at: scale, forcedCollapsed: viewModel.toolWindows.isMaximized
        )
        return SidebarHiddenMainLayout.resolve(window: titlebarGeometry, contentLeadingEdge: railColumn ?? 0)
    }
}
