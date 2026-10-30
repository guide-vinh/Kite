import SwiftUI

/// A project window's content once its workspace is known: the workspace with its own error banner, titled with the
/// project's folder name, and published to the menu commands as the key window's workspace (`\.workspace`).
struct ProjectWindowContent: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        WorkspaceView(viewModel: viewModel) {
            ErrorBannerView(message: viewModel.errorMessage, dismiss: viewModel.dismissError)
        }
        .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
        .windowChrome(.workspace, title: viewModel.projectName)
        .focusedSceneValue(\.workspace, viewModel)
    }
}
