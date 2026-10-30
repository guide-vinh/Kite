import SwiftUI

/// A project window's content once its workspace is known: the workspace with its own error banner, titled with the
/// project's folder name ("<file> — <project>" while a file is open in the editor), with the window's unsaved-changes
/// dialog and the Quick Open card (⌘P) over everything, and published to the menu commands as the key window's
/// workspace (`\.workspace`).
struct ProjectWindowContent: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        WorkspaceView(viewModel: viewModel) {
            ErrorBannerView(message: viewModel.errorMessage, dismiss: viewModel.dismissError)
        }
        .overlay(alignment: .top) {
            if viewModel.quickOpen.isPresented {
                QuickOpenOverlay(viewModel: viewModel.quickOpen, icons: viewModel.icons)
            }
        }
        .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
        .windowChrome(.workspace, title: viewModel.windowTitle)
        .unsavedChangesDialog(viewModel.unsavedChanges)
        .focusedSceneValue(\.workspace, viewModel)
    }
}
