import AppKit

/// `EventMonitorInstalling` over AppKit's local event monitors: they see the app's events before any window or view
/// (also the terminal's), and the handler's return value is what AppKit delivers.
@MainActor
final class AppKitEventMonitorInstaller: EventMonitorInstalling {
    func addLocalMonitor(
        matching mask: NSEvent.EventTypeMask,
        handler: @escaping (NSEvent) -> NSEvent?
    ) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: mask, handler: handler)
    }

    func removeMonitor(_ monitor: Any) {
        NSEvent.removeMonitor(monitor)
    }
}
