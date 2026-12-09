import AppKit

extension AppEnvironment {
    /// A double click on a window's empty top band (`TitlebarDoubleClickMonitor`), with the action System Settings
    /// gives at that click. Built here, installed by `KiteApp` once a window appears (as double-⇧), so building an
    /// environment installs nothing.
    func makeTitlebarDoubleClickMonitor() -> TitlebarDoubleClickMonitor {
        TitlebarDoubleClickMonitor(installer: AppKitEventMonitorInstaller()) {
            TitlebarDoubleClickAction.current(in: .standard)
        }
    }
}
