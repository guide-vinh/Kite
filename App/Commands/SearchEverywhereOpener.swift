import AppKit

/// Opens Search Everywhere on its All tab for double-⇧ (`DoubleShiftMonitor`) in the key project window, and only
/// there: not while an app-modal window runs or the key window has a sheet attached (a dialog keeps the keyboard), and
/// not when the key window is not a project window (Welcome, Settings).
@MainActor
final class SearchEverywhereOpener {
    private let workspaces: @MainActor () -> [WorkspaceViewModel]
    private let keyWindow: @MainActor () -> NSWindow?
    private let modalWindow: @MainActor () -> NSWindow?

    /// - Parameters:
    ///   - workspaces: the open project windows' workspaces (`WorkspaceRegistry.openWorkspaces`).
    ///   - keyWindow: `NSApp.keyWindow` in the app.
    ///   - modalWindow: `NSApp.modalWindow` in the app.
    init(
        workspaces: @escaping @MainActor () -> [WorkspaceViewModel],
        keyWindow: @escaping @MainActor () -> NSWindow?,
        modalWindow: @escaping @MainActor () -> NSWindow?
    ) {
        self.workspaces = workspaces
        self.keyWindow = keyWindow
        self.modalWindow = modalWindow
    }

    /// Shows Search Everywhere (All) in the key project window; `false` when no project window may take it.
    @discardableResult
    func open() -> Bool {
        guard modalWindow() == nil, let window = keyWindow(), window.attachedSheet == nil else {
            return false
        }
        let identity = ObjectIdentifier(window)
        guard let workspace = workspaces().first(where: { $0.hostsWindow?(identity) == true }) else {
            return false
        }
        workspace.showSearchEverywhere(.all)
        return true
    }
}
