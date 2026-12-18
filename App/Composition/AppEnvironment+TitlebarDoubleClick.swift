import AppKit
import CoreKit

extension AppEnvironment {
    /// A double click on a window's empty top band (`TitlebarDoubleClickMonitor`), with the action System Settings
    /// gives at that click. Built here, installed by `KiteApp` once a window appears (as double-⇧), so building an
    /// environment installs nothing.
    func makeTitlebarDoubleClickMonitor() -> TitlebarDoubleClickMonitor {
        let subsystem = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let logger = LoggerFactory(subsystem: subsystem).logger(for: .app)
        return TitlebarDoubleClickMonitor(
            installer: AppKitEventMonitorInstaller(),
            trace: TitlebarDoubleClickTrace(logger: logger)
        ) {
            TitlebarDoubleClickAction.currentSystem()
        }
    }
}
