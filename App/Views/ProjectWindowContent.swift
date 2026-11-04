import SwiftUI

/// A project window's content once its workspace is known: the workspace with its own error banner, titled with the
/// project's folder name ("<file> — <project>" while a file is open in the editor), with the window's unsaved-changes
/// dialog and the Search Everywhere card (also Go to File, Find Action), the Recent Files card or the Go to Line card
/// over everything, and published to the menu commands as the key window's workspace (`\.workspace`).
///
/// The terminal's Terminate / Cancel dialog sits on the inner workspace view, inside a container that carries the
/// unsaved-changes dialog, so two confirmation dialogs never sit on the same view.
struct ProjectWindowContent: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        VStack(spacing: 0) {
            WorkspaceView(viewModel: viewModel) {
                ErrorBannerView(message: viewModel.errorMessage, dismiss: viewModel.dismissError)
            }
            .terminalTerminationDialog(viewModel.terminal.terminationPrompter)
        }
        .overlay(alignment: .top) {
            if viewModel.searchEverywhere.isPresented {
                SearchEverywhereOverlay(viewModel: viewModel.searchEverywhere, icons: viewModel.icons)
            } else if viewModel.quickOpen.isPresented {
                QuickOpenOverlay(viewModel: viewModel.quickOpen, icons: viewModel.icons)
            } else if viewModel.goToLine.isPresented {
                GoToLineOverlay(viewModel: viewModel.goToLine)
            }
        }
        .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
        .windowChrome(.workspace, title: viewModel.windowTitle)
        .unsavedChangesDialog(viewModel.unsavedChanges)
        .focusedSceneValue(\.workspace, viewModel)
    }
}
