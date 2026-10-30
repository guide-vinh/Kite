import AppKit
import SwiftUI

/// The workspace of an open project: sidebar | main area over bottom panel. The main column starts at the window's
/// top edge with an empty window-drag strip as high as the traffic-light row; the error banner sits under it.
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
                WindowDragStrip()
                    .frame(height: titlebarGeometry.rowHeight)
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
}
