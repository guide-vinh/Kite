import AppKit
import SwiftUI

/// The root of one project window (`WindowGroup` value: the window's `ProjectWindowID`). The window holds the projects
/// `ProjectWindowsModel` lists for its id and shows the active one (brief 42c). The views of each project are built
/// the first time it is shown and then kept, invisible while another project is shown (`ProjectWindowSlot`, UX1-01):
/// a switch rebuilds nothing, and the tree and Changes keep their scroll positions. The keyboard goes back to the
/// part of the shown project that had it (UX1-02, `WorkspaceViewModel+FocusOwner`). Each claimed workspace's
/// background work (watcher, first listing, index) runs once, from the claim until it closes
/// (`WorkspaceViewModel.startForLifetime()`), so a switch restarts nothing.
///
/// Once the launch restore ran (`ProjectWindowsModel.restoreIfNeeded()`), the view claims its id: a second view for
/// the same id, or a view for an id without a record (the system restored a window Kite no longer knows), closes. Then
/// it validates each of its projects and claims its workspace from the registry; a folder that is gone reports its
/// error in the Welcome window and leaves the window, and a project another window shows
/// (`WorkspaceClaim.shownElsewhere`) leaves it too. A window left without projects closes. When the window really
/// closes, the registry closes the workspaces of all its projects and, if no project window remains, the Welcome
/// window opens. Quitting the app closes every workspace but keeps the windows' records for the next launch.
struct ProjectWindowView: View {
    /// The shown project's views lie above the hidden ones.
    private static let shownZIndex: Double = 1
    private static let hiddenZIndex: Double = 0

    let windowID: ProjectWindowID?
    let windows: ProjectWindowsModel
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry
    /// The app-wide project rail drawn in this window (`nil`: no rail).
    var rail: ProjectRailViewModel?
    /// Learns this window for the rail's switching (`nil`: not registered).
    var windowSwitcher: AppKitProjectWindowSwitcher?
    /// The app-wide project switcher whose card this window can show (`nil`: none).
    var projectSwitcher: ProjectSwitcherViewModel?
    /// The workspaces this window claimed, by project URL.
    @State private var claimed: [URL: WorkspaceViewModel] = [:]
    /// The projects whose views were built (shown once): kept until the project leaves the window.
    @State private var keptAlive: Set<URL> = []
    /// This window's identity for `ProjectWindowsModel.claim(_:token:)` and `WorkspaceRegistry.claimWorkspace`.
    @State private var windowToken = UUID()
    @State private var closesWindow = false
    @State private var screen = ProjectWindowScreenState()
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
    }

    /// This window's projects, in rail order.
    private var projects: [URL] {
        windowID.map(windows.projects(in:)) ?? []
    }

    private var activeURL: URL? {
        windowID.flatMap(windows.activeProject(in:))
    }

    private var active: WorkspaceViewModel? {
        activeURL.flatMap { claimed[$0] }
    }

    private var hooks: ProjectWindowHooks? {
        windowID.map { id in
            ProjectWindowHooks(
                id: id, windows: windows, workspaces: projects.compactMap { claimed[$0] }, screen: screen,
                windowSwitcher: windowSwitcher, projectSwitcher: projectSwitcher
            )
        }
    }

    var body: some View {
        singleContent
            .background {
                ProjectWindowObserver(
                    onWillClose: windowWillClose,
                    isDocumentEdited: hooks?.isDocumentEdited ?? false,
                    closesWindow: closesWindow,
                    shouldClose: hooks?.shouldClose,
                    installWindowActivator: hooks?.installWindowActivator,
                    installWindowMatcher: hooks?.installWindowMatcher,
                    onWindowAttached: active == nil ? nil : windowAttached,
                    onBecameKey: active == nil ? nil : hooks?.windowBecameKey,
                    onOcclusionChange: hooks?.occlusionChanged,
                    onFullScreenChange: fullScreenChanged,
                    restoresFullScreen: active != nil && windowID.flatMap(windows.record(for:))?.isFullScreen == true,
                    onFrameChange: frameChanged,
                    restoresFrame: windowID.flatMap(windows.record(for:))?.frame
                )
            }
            .environment(\.projectRail, rail)
            .environment(\.terminalBellJump, hooks?.maximizedBell(rail: rail))
            .environment(\.projectSwitcher, projectSwitcher)
            .task(id: projects) {
                await resolveWorkspaces()
            }
            .onChange(of: activeURL, initial: true) { previous, url in
                activeProjectChanged(from: previous, to: url)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                workspaces.prepareForTermination()
                windows.prepareForTermination()
            }
    }

    /// `content` as one view. A `WindowGroup` reads its content as a view list, and over a list `body`'s modifiers
    /// apply to each branch of `content`: the observer would be rebuilt when the workspace arrives, and the outgoing
    /// one, updated last, would leave the workspace a matcher and an activator bound to a dead view.
    private var singleContent: some View {
        ZStack {
            content
        }
    }

    /// The views of every project shown so far, the active one on top and the only one visible (UX1-01), under the
    /// window's chrome titled for the active project.
    private var content: some View {
        ProjectWindowChrome(active: active, placeholderTitle: activeURL?.lastPathComponent ?? "") {
            ZStack {
                ForEach(projects.filter { keptAlive.contains($0) || $0 == activeURL }, id: \.self) { url in
                    if let workspace = claimed[url] {
                        ProjectWindowSlot(workspace: workspace, isShown: url == activeURL)
                            .zIndex(url == activeURL ? Self.shownZIndex : Self.hiddenZIndex)
                    }
                }
                if active == nil {
                    palette.contentBackground
                        .ignoresSafeArea()
                        .frame(
                            minWidth: scale.length(Layout.windowMinWidth),
                            minHeight: scale.length(Layout.windowMinHeight)
                        )
                }
            }
        }
    }

    /// MAXRESTORE: the window's full screen, remembered for the next launch.
    private func fullScreenChanged(_ isFullScreen: Bool) {
        if let windowID {
            windows.setFullScreen(isFullScreen, in: windowID)
        }
    }

    /// STATEFIX: the window's frame, remembered for the next launch.
    private func frameChanged(_ frame: WindowFrame) {
        if let windowID {
            windows.setFrame(frame, in: windowID)
        }
    }

    private func windowAttached(_ window: NSWindow) {
        screen.window = window
        hooks?.registerWindow?(window)
    }

    /// Claims the window, then the workspace of each project not claimed yet; forgets the projects that left.
    private func resolveWorkspaces() async {
        guard let windowID else {
            closeEmptyWindow()
            return
        }
        await windows.restoreIfNeeded()
        guard windows.claim(windowID, token: windowToken) else {
            if windows.record(for: windowID) == nil, workspaces.showsWelcome {
                presenter.showWelcome() // A window Kite no longer knows, and nothing else is open.
            }
            closesWindow = true
            return
        }
        presenter.installWindowOpener()
        for url in windows.projects(in: windowID) where claimed[url] == nil {
            await claimWorkspace(url)
        }
        let current = windows.projects(in: windowID)
        for url in claimed.keys where !current.contains(url) {
            claimed[url] = nil
            keptAlive.remove(url)
            windowSwitcher?.unregister(url)
        }
        if current.isEmpty {
            closeEmptyWindow()
        }
        hooks?.applyVisibility()
    }

    private func claimWorkspace(_ url: URL) async {
        guard let project = await picker.project(forWindow: url) else {
            windows.removeProject(url)
            return
        }
        switch workspaces.claimWorkspace(for: project, window: windowToken) {
        case let .owner(owned):
            owned.startForLifetime() // Runs while the project is in the window, shown or not, until it closes.
            claimed[url] = owned
        case .shownElsewhere:
            windows.removeProject(url)
        }
    }

    /// A window without projects (all gone, or none to begin with) closes; the Welcome window shows the errors.
    private func closeEmptyWindow() {
        if claimed.isEmpty || workspaces.showsWelcome {
            presenter.showWelcome()
        }
        closesWindow = true
    }

    /// Another project became active: only it is "in view" now, and the switcher learns it was activated. The project
    /// left keeps its keyboard owner, its invisible views give the keyboard up, and the one shown gets its own back
    /// (UX1-02).
    private func activeProjectChanged(from previous: URL?, to url: URL?) {
        if let url {
            keptAlive.insert(url) // Its views are built now: kept from here on.
        }
        if let previous, previous != url, let hidden = claimed[previous], hidden.projectWillHide(),
           let window = screen.window, (window.firstResponder as? NSView)?.isHiddenOrHasHiddenAncestor ?? false
        {
            // Only a responder left inside the hidden project: the shown project's card field may have taken the
            // keyboard already, as its views were shown (review A M1).
            window.makeFirstResponder(nil)
        }
        hooks?.applyVisibility()
        if let url, let shown = claimed[url] {
            shown.projectDidShow()
            projectSwitcher?.projectActivated(url)
        }
    }

    private func windowWillClose() {
        if let windowID {
            windows.windowClosed(windowID, token: windowToken)
        }
        for url in claimed.keys {
            windowSwitcher?.unregister(url)
            projectSwitcher?.projectClosed(url)
            workspaces.close(url)
        }
        claimed = [:]
        rail?.projectsDidChange()
        if workspaces.showsWelcome {
            presenter.showWelcome()
        }
    }
}
