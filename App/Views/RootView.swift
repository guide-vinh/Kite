import SwiftUI

/// Window content: the welcome screen or the open project's workspace, with the error banner on top.
struct RootView: View {
    let viewModel: ProjectPickerViewModel

    var body: some View {
        content
            .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
            .overlay(alignment: .top) {
                if let message = viewModel.errorMessage {
                    ErrorBannerView(message: message) {
                        viewModel.dismissError()
                    }
                } else if let workspace = viewModel.workspace, let message = workspace.errorMessage {
                    ErrorBannerView(message: message) {
                        workspace.dismissError()
                    }
                }
            }
            .navigationTitle(viewModel.windowTitle)
            .task {
                await viewModel.restoreLastProject()
            }
    }

    @ViewBuilder private var content: some View {
        if let workspace = viewModel.workspace {
            WorkspaceView(viewModel: workspace)
        } else {
            WelcomeView(viewModel: viewModel)
        }
    }
}
