import AppKit
import Foundation

/// Where a click on a terminal notification goes (brief 50-peer-5 item 5): Kite comes forward; when the tab still
/// exists, its project becomes the active one of its window (brief 42c), the window comes to the front, the container
/// that hosts the tab shows (the Terminal tool window, or the editor area for an editor-area tab), the tab is selected
/// and its terminal takes the keyboard (after any open card closes, as for a tool window key); the tab counts as looked
/// at (`TerminalTabsViewModel.noteLookedAt`: its bell mark and "needs you" go). A closed tab or project: Kite comes
/// forward only.
///
/// The sessions board (G3) also opens its rows here, and reviews them (`review`): the same path up to the tab's
/// selection, then G2's Review Session Changes on that workspace instead of the terminal's focus.
@MainActor
final class TerminalNotificationRouter {
    private let windows: ProjectWindowsModel
    private let workspaces: WorkspaceRegistry
    private let bringForward: @MainActor (ProjectWindowID) -> Void
    private let activateApp: @MainActor () -> Void
    /// Times each `open` (A8, `FocusJumpTimer`); `nil`: not timed.
    private let timer: FocusJumpTimer?

    init(
        windows: ProjectWindowsModel,
        workspaces: WorkspaceRegistry,
        bringForward: @escaping @MainActor (ProjectWindowID) -> Void,
        activateApp: @escaping @MainActor () -> Void = { AppActivator.activate() },
        timer: FocusJumpTimer? = nil
    ) {
        self.windows = windows
        self.workspaces = workspaces
        self.bringForward = bringForward
        self.activateApp = activateApp
        self.timer = timer
    }

    func open(_ target: TerminalNotificationTarget?) {
        timer?.begin()
        guard let workspace = present(target) else {
            return
        }
        timer?.mark("present")
        let tab = target?.tab
        workspace.performToolWindowFocusMove { [weak workspace, timer] in
            // The tab's own host (ContainerReveal): an editor-area tab is shown with the keyboard where it is, never by
            // forcing the hidden panel open (CROSSMODE F13: that wrote Terminal shown app-wide in Tabs layout and
            // undid the editor area's maximize).
            guard let workspace, let tab else { return }
            workspace.focusTerminal(tab)
            timer?.mark("focusMove")
            timer?.expect(workspace.terminal.tabs.first { $0.id == tab }?.hostedView)
        }
    }

    /// The board's Review: as `open` up to the tab's selection, then the Changes tool window on "This session" for
    /// that tab (`WorkspaceViewModel.reviewSessionChanges()`). The keyboard stays where it is in that window.
    func review(_ target: TerminalNotificationTarget) {
        present(target)?.reviewSessionChanges()
    }

    /// Send to Coordinator… from the board (G9): as `open` up to the tab's selection; the keyboard is left to the sheet
    /// that follows.
    func reveal(_ target: TerminalNotificationTarget) {
        present(target)
    }

    /// Why `target` cannot be reviewed (`SessionChangesViewModel.unavailableReason(forTab:)`); a closed tab or
    /// project has no AI session. `nil` when it can.
    func reviewUnavailableReason(_ target: TerminalNotificationTarget) -> SessionChangesUnavailableReason? {
        guard let workspace = workspace(of: target) else {
            return .noAISession
        }
        return workspace.sessionChanges.unavailableReason(forTab: target.tab)
    }

    /// Kite forward; when the tab exists, its project active in its window, the window in front and the tab
    /// selected. Returns that tab's workspace, `nil` for a closed tab or project.
    @discardableResult
    private func present(_ target: TerminalNotificationTarget?) -> WorkspaceViewModel? {
        activateApp()
        guard let target, let id = windows.window(containing: target.project),
              let workspace = workspace(of: target)
        else {
            return nil
        }
        windows.activate(target.project, in: id)
        bringForward(id)
        workspace.terminal.select(id: target.tab)
        workspace.terminal.noteLookedAt(target.tab) // The jump is a look, also at a tab in view already (F1).
        return workspace
    }

    /// The open workspace that still has the target's tab.
    private func workspace(of target: TerminalNotificationTarget) -> WorkspaceViewModel? {
        guard let workspace = workspaces.existingWorkspace(for: target.project),
              workspace.terminal.tabs.contains(where: { $0.id == target.tab })
        else {
            return nil
        }
        return workspace
    }
}
