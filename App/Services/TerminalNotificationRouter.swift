import AppKit
import Foundation

/// Where a click on a terminal notification goes (brief 50-peer-5 item 5): Kite comes forward; when the tab still
/// exists, its project becomes the active one of its window (brief 42c), the window comes to the front, the Terminal
/// tool window shows, the tab is selected and its terminal takes the keyboard (after any open card closes, as for a
/// tool window key). A closed tab or project: Kite comes forward only.
@MainActor
final class TerminalNotificationRouter {
    private let windows: ProjectWindowsModel
    private let workspaces: WorkspaceRegistry
    private let bringForward: @MainActor (ProjectWindowID) -> Void
    private let activateApp: @MainActor () -> Void

    init(
        windows: ProjectWindowsModel,
        workspaces: WorkspaceRegistry,
        bringForward: @escaping @MainActor (ProjectWindowID) -> Void,
        activateApp: @escaping @MainActor () -> Void = { NSApp.activate() }
    ) {
        self.windows = windows
        self.workspaces = workspaces
        self.bringForward = bringForward
        self.activateApp = activateApp
    }

    func open(_ target: TerminalNotificationTarget?) {
        activateApp()
        guard let target, let id = windows.window(containing: target.project),
              let workspace = workspaces.existingWorkspace(for: target.project),
              workspace.terminal.tabs.contains(where: { $0.id == target.tab })
        else {
            return
        }
        windows.activate(target.project, in: id)
        bringForward(id)
        workspace.terminal.select(id: target.tab)
        workspace.performToolWindowFocusMove { [weak workspace] in
            workspace?.toolWindows.showAndFocus(.terminal)
        }
    }
}
