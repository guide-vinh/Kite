import AppKit

/// Lets a project window refuse to close while its document has unsaved changes.
///
/// SwiftUI owns the window's delegate, so this proxy is installed IN FRONT of it: `windowShouldClose(_:)` first asks
/// `shouldClose`, then the original delegate; every other delegate message is forwarded unchanged to the original
/// delegate (`responds(to:)` / `forwardingTarget(for:)`). `uninstall()` puts the original delegate back. The window
/// holds its delegate weakly, so the owner (`ProjectWindowObserverView`) keeps this object alive.
@MainActor
final class WindowCloseGuard: NSObject, NSWindowDelegate {
    /// Asked before the window closes; `false` keeps it open (the owner then asks the user and calls
    /// `closeWithoutAsking()` if the window should close after all).
    var shouldClose: (@MainActor () -> Bool)?

    private weak var window: NSWindow?
    /// The delegate SwiftUI installed. Read by the forwarding overrides, which AppKit calls on the main thread
    /// but which are not main-actor isolated; it is only ever written on the main actor.
    private nonisolated(unsafe) weak var original: (any NSWindowDelegate)?
    /// The next close was already confirmed: do not ask again.
    private var isClosingConfirmed = false
    /// Receives the notification messages the window still sends after `original` is gone (see the sink's comment).
    private nonisolated let notificationSink = WindowDelegateNotificationSink()

    /// Whether the proxy is currently the window's delegate.
    var isInstalled: Bool {
        guard let window else {
            return false
        }
        return window.delegate === self
    }

    /// Becomes `window`'s delegate, remembering the current one. Re-installing over a delegate set later (SwiftUI may
    /// replace it) adopts that one as the new original.
    func install(on window: NSWindow) {
        if self.window !== window {
            uninstall()
        }
        guard window.delegate !== self else {
            return
        }
        self.window = window
        original = window.delegate
        window.delegate = self
    }

    /// Restores the original delegate (only if this proxy is still the window's delegate).
    func uninstall() {
        if let window, window.delegate === self {
            window.delegate = original
        }
        window = nil
        original = nil
    }

    /// Closes the window without asking `shouldClose` (the user already confirmed); the original delegate is still
    /// asked.
    func closeWithoutAsking() {
        isClosingConfirmed = true
        window?.performClose(nil)
        isClosingConfirmed = false
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if !isClosingConfirmed, let shouldClose, !shouldClose() {
            return false
        }
        return original?.windowShouldClose?(sender) ?? true
    }

    /// The original delegate's full-screen options for `proposed`, or `nil` when it does not choose them
    /// (`WindowCloseGuard+FullScreen` answers that message itself, so it is not forwarded on its own).
    func forwardedFullScreenOptions(
        _ window: NSWindow,
        _ proposed: NSApplication.PresentationOptions
    ) -> NSApplication.PresentationOptions? {
        original?.window?(window, willUseFullScreenPresentationOptions: proposed)
    }

    // MARK: Forwarding

    override nonisolated func responds(to selector: Selector?) -> Bool {
        if super.responds(to: selector) {
            return true
        }
        return original?.responds(to: selector) ?? false
    }

    override nonisolated func forwardingTarget(for selector: Selector?) -> Any? {
        if let original, original.responds(to: selector) {
            return original
        }
        if notificationSink.responds(to: selector) {
            return notificationSink
        }
        return super.forwardingTarget(for: selector)
    }
}
