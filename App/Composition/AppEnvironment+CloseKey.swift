import AppKit

extension AppEnvironment {
    /// ⌘W on the focused tab (`CloseKeyMonitor`), acting on the key project window's workspace. Built here, installed
    /// by `KiteApp` once a window appears (as ⌘`), so building an environment installs nothing.
    func makeCloseKeyMonitor() -> CloseKeyMonitor {
        let (registry, keymapSettings) = (workspaces, keymapSettings)
        return CloseKeyMonitor(
            installer: AppKitEventMonitorInstaller(), keymap: { keymapSettings.keymap }
        ) { [weak registry] in
            guard let registry, NSApp.modalWindow == nil,
                  let workspace = Self.keyWorkspace(in: registry.openWorkspaces, keyWindow: NSApp.keyWindow)
            else {
                return nil
            }
            return CloseTarget(terminal: workspace.terminal, workspace: workspace)
        }
    }

    /// The workspace shown in the key project window; `nil` when the key window has a sheet (a dialog keeps the
    /// keyboard) or is no project window (Welcome, Settings).
    static func keyWorkspace(in workspaces: [WorkspaceViewModel], keyWindow: NSWindow?) -> WorkspaceViewModel? {
        guard let keyWindow, keyWindow.attachedSheet == nil else {
            return nil
        }
        let identity = ObjectIdentifier(keyWindow)
        return workspaces.first { $0.hostsWindow?(identity) == true }
    }
}
