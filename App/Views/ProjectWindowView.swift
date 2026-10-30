import AppKit
import SwiftUI

/// The root of one project window (`WindowGroup` value: the project's canonical URL).
///
/// It gets its workspace from the registry once the folder is validated; a folder that is gone (e.g. a window the
/// system restored after the folder was deleted) reports its error in the Welcome window, which it opens, and the
/// window dismisses itself. When the window really closes, the registry closes its workspace (only this window's
/// terminal sessions end) and, if no project window remains, the Welcome window opens. Quitting the app closes every
/// workspace but keeps the list of open projects for the next launch.
struct ProjectWindowView: View {
    let url: URL?
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry
    @State private var workspace: WorkspaceViewModel?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow)
    }

    var body: some View {
        content
            .background {
                ProjectWindowObserver(
                    onWillClose: windowWillClose,
                    isDocumentEdited: workspace?.editor.isDirty ?? false,
                    shouldClose: shouldClose
                )
            }
            .task {
                await resolveWorkspace()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                workspaces.prepareForTermination()
            }
    }

    @ViewBuilder private var content: some View {
        if let workspace {
            ProjectWindowContent(viewModel: workspace)
        } else {
            palette.contentBackground
                .ignoresSafeArea()
                .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
                .windowChrome(.workspace, title: url?.lastPathComponent ?? "")
        }
    }

    private func resolveWorkspace() async {
        guard workspace == nil else {
            return
        }
        guard let project = await picker.project(forWindow: url) else {
            presenter.showWelcome()
            if let url {
                presenter.dismissProjectWindow(url)
            } else {
                dismiss()
            }
            return
        }
        workspace = workspaces.workspace(for: project)
    }

    /// Asks the workspace before the window closes (unsaved changes); a window still loading closes at once.
    private var shouldClose: (@MainActor (_ close: @escaping @MainActor () -> Void) -> Bool)? {
        guard let workspace else {
            return nil
        }
        return { @MainActor close in
            workspace.shouldCloseWindow(close)
        }
    }

    private func windowWillClose() {
        if let workspace {
            workspaces.close(workspace.project.url)
        }
        if workspaces.showsWelcome {
            presenter.showWelcome()
        }
    }
}
