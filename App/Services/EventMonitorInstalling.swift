import AppKit

/// Installs and removes an app-level local event monitor (`NSEvent.addLocalMonitorForEvents`). The app uses the real
/// one (`AppKitEventMonitorInstaller`) for double-⇧ (`DoubleShiftMonitor`) and ⌘` (`ProjectCycleKeyMonitor`); tests
/// pass a fake that keeps the handler, so events can be fed through the monitor path without any real input.
@MainActor
protocol EventMonitorInstalling: AnyObject {
    /// Installs `handler` for events of `mask`; returns the token `removeMonitor(_:)` takes (`nil` if none).
    func addLocalMonitor(
        matching mask: NSEvent.EventTypeMask,
        handler: @escaping (NSEvent) -> NSEvent?
    ) -> Any?

    func removeMonitor(_ monitor: Any)
}
