import AppKit
import SwiftUI

/// The workspace of an open project: sidebar | main area over bottom panel.
struct WorkspaceView: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        WorkspaceSplitView(layout: viewModel.layout) {
            SidebarView(viewModel: viewModel)
        } main: {
            WorkspaceMainView(viewModel: viewModel)
        } bottom: {
            EmptyPaneView(
                title: "workspace.bottom.title",
                message: "workspace.bottom.empty",
                systemImage: SymbolName.terminal
            )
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            viewModel.saveLayout()
        }
    }
}
