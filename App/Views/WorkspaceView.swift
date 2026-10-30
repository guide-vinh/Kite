import AppKit
import SwiftUI

/// The workspace of an open project: sidebar | main area over bottom panel. The main column starts at the window's
/// top edge with its top row, as high as the traffic-light row and level with the sidebar's title row: the editor tab
/// strip while tabs are open (its empty space drags the window), otherwise an empty window-drag strip. The error banner
/// and the main area (`WorkspaceMainView`) follow directly under it.
///
/// The top row is drawn above the content below it (`zIndex`): that content's backgrounds (`.background(_:)` ignores
/// safe-area edges by default) reach up into the title-bar row, and as later stack children they would otherwise sit
/// on top there and take its hit tests, so the row's window-drag view (`WindowDragView`) would never get the click.
struct WorkspaceView<Banner: View>: View {
    let viewModel: WorkspaceViewModel
    @ViewBuilder let banner: Banner
    /// Read here and passed on: the main pane is hosted in its own `NSHostingView`, outside this environment.
    @Environment(\.titlebarGeometry) private var titlebarGeometry

    var body: some View {
        WorkspaceSplitView(layout: viewModel.layout) {
            SidebarView(viewModel: viewModel)
        } main: {
            VStack(spacing: 0) {
                topRow
                    .zIndex(1) // Above the content backgrounds that extend into the row (see the type's comment).
                banner
                WorkspaceMainView(viewModel: viewModel)
            }
            .ignoresSafeArea(edges: .top)
        } bottom: {
            TerminalPanelView(viewModel: viewModel.terminal, branch: viewModel.branchAccessory)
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
            EditorTabBarView(viewModel: viewModel, height: titlebarGeometry.rowHeight)
        }
    }
}
