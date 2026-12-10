import AppKit

extension AppEnvironment {
    /// ⌘` / ⇧⌘` by physical key (`ProjectCycleKeyMonitor`), stepping from the key project window's project. Built
    /// here, installed by `KiteApp` once a window appears (as double-⇧), so building an environment installs nothing.
    func makeProjectCycleKeyMonitor() -> ProjectCycleKeyMonitor {
        let (registry, rail, keymapSettings) = (workspaces, projectRail, keymapSettings)
        return ProjectCycleKeyMonitor(
            installer: AppKitEventMonitorInstaller(), keymap: { keymapSettings.keymap }
        ) { [weak registry, weak rail] in
            guard let registry, let rail, NSApp.modalWindow == nil,
                  let current = Self.keyProjectURL(in: registry.openWorkspaces, keyWindow: NSApp.keyWindow)
            else {
                return false
            }
            return rail.goToAdjacentProject($0, from: current)
        }
    }

    /// The project of the key project window; `nil` when the key window has a sheet (a dialog keeps the keyboard) or
    /// is no project window (Welcome, Settings).
    static func keyProjectURL(in workspaces: [WorkspaceViewModel], keyWindow: NSWindow?) -> URL? {
        guard let keyWindow, keyWindow.attachedSheet == nil else {
            return nil
        }
        let identity = ObjectIdentifier(keyWindow)
        return workspaces.first { $0.hostsWindow?(identity) == true }?.project.url
    }
}
