import SwiftUI

/// Window content: the Welcome screen or the open project's workspace. Each places the error banner as a bar at
/// the top of its content column; the title bar follows the content (`WindowChromeModifier`).
struct RootView: View {
    let viewModel: ProjectPickerViewModel

    var body: some View {
        content
            .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
            .windowChrome(
                viewModel.workspace == nil ? .welcome : .workspace,
                title: viewModel.windowTitle
            )
            .task {
                await viewModel.restoreLastProject()
            }
    }

    @ViewBuilder private var content: some View {
        if let workspace = viewModel.workspace {
            WorkspaceView(viewModel: workspace) {
                ErrorBannerView(viewModel: viewModel)
            }
        } else {
            WelcomeView(viewModel: viewModel)
        }
    }
}
