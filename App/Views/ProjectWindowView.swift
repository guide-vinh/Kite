import AppKit
import SwiftUI

/// The root of one project window (`WindowGroup` value: the project's canonical URL).
///
/// It claims its workspace from the registry once the folder is validated. A folder that is gone reports its error in
/// the Welcome window, which it opens, and the window closes itself; so does a window without a folder (the system
/// restored it without its value) and a window whose canonical project another window already shows
/// (`WorkspaceClaim.shownElsewhere`): a project never has two windows. When the window really closes, the registry
/// closes its workspace (only this window's
/// terminal sessions end) and, if no project window remains, the Welcome window opens. Quitting the app closes every
/// workspace but keeps the list of open projects for the next launch.
struct ProjectWindowView: View {
    let url: URL?
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry
    /// The app-wide project rail drawn in this window (`nil`: no rail).
    var rail: ProjectRailViewModel?
    /// Learns this window for the rail's switching (`nil`: not registered).
    var windowSwitcher: AppKitProjectWindowSwitcher?
    @State private var workspace: WorkspaceViewModel?
    /// This window's identity for `WorkspaceRegistry.claimWorkspace(for:window:)`.
    @State private var windowToken = UUID()
    @State private var closesWindow = false
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow)
    }

    var body: some View {
        content
            .background {
                ProjectWindowObserver(
                    onWillClose: windowWillClose,
                    isDocumentEdited: workspace?.editorTabs.isDirty ?? false,
                    closesWindow: closesWindow,
                    shouldClose: shouldClose,
                    installWindowActivator: installWindowActivator,
                    installWindowMatcher: installWindowMatcher,
                    onWindowAttached: registerWindow
                )
            }
            .environment(\.projectRail, rail)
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
                .frame(minWidth: scale.length(Layout.windowMinWidth), minHeight: scale.length(Layout.windowMinHeight))
                .windowChrome(.workspace, title: url?.lastPathComponent ?? "")
        }
    }

    private func resolveWorkspace() async {
        guard workspace == nil else {
            return
        }
        guard let project = await picker.project(forWindow: url) else {
            presenter.showWelcome()
            closesWindow = true
            return
        }
        switch workspaces.claimWorkspace(for: project, window: windowToken) {
        case let .owner(owned):
            workspace = owned
        case .shownElsewhere:
            closesWindow = true
        }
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

    /// Hands the window's bring-forward action to its workspace (the quit questions call it before asking).
    private var installWindowActivator: (@MainActor (_ activate: @escaping @MainActor () -> Void) -> Void)? {
        guard let workspace else {
            return nil
        }
        return { @MainActor activate in
            workspace.windowActivator = activate
        }
    }

    /// Hands the window's identity test to its workspace (double-⇧ finds the key window's workspace with it).
    private var installWindowMatcher: (@MainActor (_ matches: @escaping @MainActor (ObjectIdentifier) -> Bool)
        -> Void)?
    {
        guard let workspace else {
            return nil
        }
        return { @MainActor matches in
            workspace.hostsWindow = matches
        }
    }

    /// Registers the window for its project with the rail's switcher, once the project is known.
    private var registerWindow: (@MainActor (NSWindow) -> Void)? {
        guard let workspace, let windowSwitcher else {
            return nil
        }
        return { @MainActor window in
            windowSwitcher.register(window, for: workspace.project.url)
        }
    }

    private func windowWillClose() {
        if let workspace {
            windowSwitcher?.unregister(workspace.project.url)
            workspaces.close(workspace.project.url)
            rail?.projectsDidChange()
        }
        if workspaces.showsWelcome {
            presenter.showWelcome()
        }
    }
}
