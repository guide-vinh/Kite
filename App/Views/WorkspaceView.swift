import AppKit
import SwiftUI

/// The workspace of an open project: sidebar | main area over bottom panel, each tool window shown or hidden by
/// `ToolWindowsViewModel` (with the sidebar hidden the main column takes the window's full width and the tab strip
/// starts after the traffic lights; with the terminal hidden the main area takes the full height). The main column
/// starts at the window's top edge with its top row, as high as the traffic-light row and level with the sidebar's
/// title row: the editor tab strip while tabs are open (its empty space drags the window), otherwise an empty
/// window-drag strip. The error banner and the main area (`WorkspaceMainView`) follow directly under it; the main area
/// gets only the height left and clips taller content at its bottom, so the top row and the banners stay in the
/// window at its minimum size.
///
/// The top row is drawn above the content below it (`zIndex`): that content's backgrounds (`.background(_:)` ignores
/// safe-area edges by default) reach up into the title-bar row, and as later stack children they would otherwise sit
/// on top there and take its hit tests, so the row's window-drag view (`WindowDragView`) would never get the click.
struct WorkspaceView<Banner: View>: View {
    let viewModel: WorkspaceViewModel
    @ViewBuilder let banner: Banner
    /// Read here and passed on: the main pane is hosted in its own `NSHostingView`, outside this environment.
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    /// The project rail, drawn on the sidebar column's leading side when the window has one (`ProjectRailSidebar`).
    @Environment(\.projectRail) private var projectRail

    var body: some View {
        WorkspaceSplitView(
            layout: viewModel.layout,
            toolWindows: viewModel.toolWindows,
            sidebarLeadingWidth: projectRail == nil ? 0 : Layout.projectRailColumnWidth
        ) {
            if viewModel.toolWindows.isSidebarVisible {
                ProjectRailSidebar(workspace: viewModel) {
                    SidebarView(viewModel: viewModel)
                }
            } else {
                // Hidden: no list keeps keyboard focus in the collapsed column; the rail is collapsed with it (its
                // ⌥⌘1…9 menu items still work).
                Color.clear
            }
        } main: {
            VStack(spacing: 0) {
                topRow
                    .zIndex(1) // Above the content backgrounds that extend into the row (see the type's comment).
                banner
                WorkspaceMainView(viewModel: viewModel)
                    // [layout] step 24: the main area takes only the height left under the top row and the banner,
                    // even when its content (Get Info, the project summary) is taller: that content is cut off at the
                    // bottom. Without this the column overflowed the pane and, centred in it, pushed the tab strip and
                    // the banners out of the window at the minimum window size. The mask ignores the safe area, so
                    // only the bottom overflow is cut: the content's background still reaches up under the top row
                    // (as `.clipped()` would not allow).
                    .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
                    .mask { Rectangle().ignoresSafeArea() }
            }
            .ignoresSafeArea(edges: .top)
        } bottom: {
            TerminalPanelView(
                viewModel: viewModel.terminal, branch: viewModel.branchAccessory,
                focusRequest: viewModel.toolWindows.focusRequest(for: .terminal),
                takeFocusRequest: { [toolWindows = viewModel.toolWindows] in
                    toolWindows.takeFocusRequest(for: .terminal)
                }
            )
        }
        .focusedSceneValue(\.terminalTabs, viewModel.terminal)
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

    @ViewBuilder private var topRow: some View {
        if viewModel.editorTabs.tabs.isEmpty {
            WindowDragStrip()
                .frame(height: titlebarGeometry.rowHeight)
        } else {
            EditorTabBarView(viewModel: viewModel, height: titlebarGeometry.rowHeight, leadingInset: topRowInset)
        }
    }

    /// The traffic lights' width while the sidebar (whose top row holds them otherwise) is hidden.
    private var topRowInset: CGFloat {
        viewModel.toolWindows.isSidebarVisible ? 0 : titlebarGeometry.leadingInset
    }
}
