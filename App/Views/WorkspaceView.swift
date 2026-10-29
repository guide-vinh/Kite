import AppKit
import SwiftUI

/// The workspace of an open project: sidebar | main area over bottom panel.
struct WorkspaceView: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        WorkspaceSplitView(layout: viewModel.layout) {
            EmptyPaneView(
                title: "workspace.sidebar.title",
                message: "workspace.sidebar.empty",
                systemImage: SymbolName.sidebar
            )
        } main: {
            ProjectSummaryView(name: viewModel.projectName, path: viewModel.projectPath)
        } bottom: {
            EmptyPaneView(
                title: "workspace.bottom.title",
                message: "workspace.bottom.empty",
                systemImage: SymbolName.terminal
            )
        }
        .onDisappear {
            viewModel.saveLayout()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            viewModel.saveLayout()
        }
    }
}
