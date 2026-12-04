import AppKit

/// Swallows the notification-style `NSWindowDelegate` messages that reach `WindowCloseGuard` after the delegate it
/// forwards to has gone.
///
/// When a delegate is set, `NSWindow` registers it with the notification center once, for every
/// `windowDidResize:`-style method it `responds(to:)` at that moment. The guard answers for the original delegate, so
/// it gets registered for the original's methods; when SwiftUI later releases that delegate (its weak `original`
/// becomes nil), the registrations stay and the next notification (a frame animation's `windowDidResize:`) would be
/// an unrecognized selector (SIGABRT, AUDITBASIC crash 2026-12-04). The guard forwards those messages here instead.
final class WindowDelegateNotificationSink: NSObject, NSWindowDelegate, Sendable {
    func windowDidResize(_: Notification) {}
    func windowDidExpose(_: Notification) {}
    func windowWillMove(_: Notification) {}
    func windowDidMove(_: Notification) {}
    func windowDidBecomeKey(_: Notification) {}
    func windowDidResignKey(_: Notification) {}
    func windowDidBecomeMain(_: Notification) {}
    func windowDidResignMain(_: Notification) {}
    func windowWillClose(_: Notification) {}
    func windowWillMiniaturize(_: Notification) {}
    func windowDidMiniaturize(_: Notification) {}
    func windowDidDeminiaturize(_: Notification) {}
    func windowDidUpdate(_: Notification) {}
    func windowDidChangeScreen(_: Notification) {}
    func windowDidChangeScreenProfile(_: Notification) {}
    func windowDidChangeBackingProperties(_: Notification) {}
    func windowWillBeginSheet(_: Notification) {}
    func windowDidEndSheet(_: Notification) {}
    func windowWillStartLiveResize(_: Notification) {}
    func windowDidEndLiveResize(_: Notification) {}
    func windowWillEnterFullScreen(_: Notification) {}
    func windowDidEnterFullScreen(_: Notification) {}
    func windowWillExitFullScreen(_: Notification) {}
    func windowDidExitFullScreen(_: Notification) {}
    func windowWillEnterVersionBrowser(_: Notification) {}
    func windowDidEnterVersionBrowser(_: Notification) {}
    func windowWillExitVersionBrowser(_: Notification) {}
    func windowDidExitVersionBrowser(_: Notification) {}
    func windowDidChangeOcclusionState(_: Notification) {}
}
