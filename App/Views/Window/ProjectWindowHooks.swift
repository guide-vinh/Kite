import AppKit

/// The hooks a project window hands its `ProjectWindowObserver`, for all the projects it holds (brief 42c): built
/// from the window's id, its workspaces (in its rail order) and the app-wide switchers on each view update.
///
/// Only the active project counts as shown in the window: its workspace alone matches the window (`hostsWindow`, so
/// double-⇧ and ⌃⌘P find it), and its terminal alone is "in view" for the bell while the window is on screen. Bringing
/// any of the window's projects forward (the quit questions) first makes it the active project.
@MainActor
struct ProjectWindowHooks {
    let id: ProjectWindowID
    let windows: ProjectWindowsModel
    /// The window's claimed workspaces, in its rail order.
    let workspaces: [WorkspaceViewModel]
    let screen: ProjectWindowScreenState
    let windowSwitcher: AppKitProjectWindowSwitcher?
    let projectSwitcher: ProjectSwitcherViewModel?

    var isDocumentEdited: Bool {
        workspaces.contains(where: \.editorTabs.isDirty)
    }

    /// One project: its own close questions, as before 42c. Several: one Terminate / Cancel question listing every
    /// project's busy tabs, then Save All / Don't Save / Cancel in each project with unsaved changes, shown in it.
    var shouldClose: (@MainActor (_ close: @escaping @MainActor () -> Void) -> Bool)? {
        guard let first = workspaces.first else {
            return nil
        }
        guard workspaces.count > 1 else {
            return { @MainActor close in first.shouldCloseWindow(close) }
        }
        let (id, windows, registry) = (id, windows, workspaces)
        return { @MainActor close in
            let closeGuard = TerminationGuard(
                workspaces: { registry.filter { windows.projects(in: id).contains($0.project.url) } },
                bringForward: { windows.activate($0.project.url, in: id) },
                scope: .window,
                reason: .closeWindow
            )
            let reply = closeGuard.shouldTerminate { mayClose in
                if mayClose {
                    close()
                }
            }
            return reply == .terminateNow
        }
    }

    var installWindowActivator: (@MainActor (_ activate: @escaping @MainActor () -> Void) -> Void)? {
        guard !workspaces.isEmpty else {
            return nil
        }
        let (id, windows, workspaces) = (id, windows, workspaces)
        return { @MainActor activate in
            for workspace in workspaces {
                let url = workspace.project.url
                workspace.windowActivator = {
                    windows.activate(url, in: id)
                    activate()
                }
            }
        }
    }

    var installWindowMatcher: (@MainActor (_ matches: @escaping @MainActor (ObjectIdentifier) -> Bool) -> Void)? {
        guard !workspaces.isEmpty else {
            return nil
        }
        let (id, windows, workspaces, switcher) = (id, windows, workspaces, projectSwitcher)
        return { @MainActor matches in
            for workspace in workspaces {
                let url = workspace.project.url
                workspace.hostsWindow = { identity in
                    windows.activeProject(in: id) == url && matches(identity)
                }
                workspace.dismissProjectSwitcher = {
                    switcher?.dismiss(in: url)
                }
                workspace.isProjectSwitcherPresented = {
                    switcher?.isPresented(in: url) ?? false
                }
            }
        }
    }

    /// Registers the window for its id and each of its projects with the rail's switcher.
    var registerWindow: (@MainActor (NSWindow) -> Void)? {
        guard let windowSwitcher else {
            return nil
        }
        let (id, urls) = (id, workspaces.map(\.project.url))
        return { @MainActor window in
            windowSwitcher.register(window, forWindow: id)
            for url in urls {
                windowSwitcher.register(window, for: url)
            }
        }
    }

    /// The window became key: it is the current window, and its active project was activated.
    var windowBecameKey: (@MainActor () -> Void)? {
        let (id, windows, switcher) = (id, windows, projectSwitcher)
        return { @MainActor in
            windows.windowBecameKey(id)
            if let active = windows.activeProject(in: id) {
                switcher?.projectActivated(active)
            }
        }
    }

    var occlusionChanged: (@MainActor (Bool) -> Void)? {
        guard !workspaces.isEmpty else {
            return nil
        }
        let hooks = self
        return { @MainActor isOnScreen in
            hooks.screen.isOnScreen = isOnScreen
            hooks.applyVisibility()
        }
    }

    /// Tells each project's terminal whether it is in view: the active project of a window on screen.
    func applyVisibility() {
        let active = windows.activeProject(in: id)
        for workspace in workspaces {
            workspace.terminal.setWindowOnScreen(screen.isOnScreen && workspace.project.url == active)
        }
    }
}
