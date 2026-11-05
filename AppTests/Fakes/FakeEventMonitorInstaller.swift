import AppKit
@testable import Kite

/// An event-monitor installer that installs nothing: it keeps the handler, so a test feeds events through exactly the
/// path AppKit's local monitor would (`handler`), and records installs and removals.
@MainActor
final class FakeEventMonitorInstaller: EventMonitorInstalling {
    private final class Token {}

    private(set) var handler: ((NSEvent) -> NSEvent?)?
    private(set) var mask: NSEvent.EventTypeMask?
    private(set) var installCount = 0
    private(set) var removeCount = 0
    private var token: Token?

    func addLocalMonitor(matching mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) -> Any? {
        installCount += 1
        self.mask = mask
        self.handler = handler
        let token = Token()
        self.token = token
        return token
    }

    func removeMonitor(_ monitor: Any) {
        if (monitor as AnyObject) === token {
            removeCount += 1
            handler = nil
            token = nil
        }
    }
}
