import AppKit
import SwiftUI

/// Hosts `ProjectWindowObserverView` in a project window's content: window tabbing off, `onWillClose` on a real
/// close of the hosting window, the close button's unsaved-changes dot, and the close guard. Place it in the
/// content's background.
struct ProjectWindowObserver: NSViewRepresentable {
    let onWillClose: () -> Void
    /// Mirrors into `NSWindow.isDocumentEdited`.
    var isDocumentEdited = false
    /// Closes the hosting window (a duplicate of a project already shown, or a window without a project).
    var closesWindow = false
    /// Asked before the window closes with `close`, the action that closes it once the user confirmed; returns
    /// `false` to keep the window open.
    var shouldClose: (@MainActor (_ close: @escaping @MainActor () -> Void) -> Bool)?
    /// Receives the action that brings the hosting window forward (`ProjectWindowObserverView.bringWindowForward()`),
    /// e.g. to store it as the workspace's `windowActivator`.
    var installWindowActivator: (@MainActor (_ activate: @escaping @MainActor () -> Void) -> Void)?
    /// Receives the test "is this the hosting window?" (`ProjectWindowObserverView.isHosted(in:)`), e.g. to store it as
    /// the workspace's `hostsWindow`.
    var installWindowMatcher: (@MainActor (_ matches: @escaping @MainActor (ObjectIdentifier) -> Bool) -> Void)?
    /// Receives the hosting window (now, or when the view joins one), e.g. to register it for the project rail.
    var onWindowAttached: (@MainActor (NSWindow) -> Void)?
    /// Called each time the hosting window becomes key (and when set while it already is), e.g. to keep the order the
    /// projects were activated in.
    var onBecameKey: (@MainActor () -> Void)?
    /// Called with whether the hosting window is on screen (when set, and on each occlusion change).
    var onOcclusionChange: (@MainActor (Bool) -> Void)?
    /// Called with `true` when the hosting window entered full screen and `false` when it left it.
    var onFullScreenChange: (@MainActor (Bool) -> Void)?
    /// The hosting window enters full screen once it is on screen (it was in full screen when the app last quit).
    var restoresFullScreen = false
    /// Called with the hosting window's frame after a move or resize outside full screen.
    var onFrameChange: (@MainActor (WindowFrame) -> Void)?
    /// The hosting window's frame when the app last quit: it opens there (once).
    var restoresFrame: WindowFrame?

    func makeNSView(context _: Context) -> ProjectWindowObserverView {
        let view = ProjectWindowObserverView()
        configure(view)
        return view
    }

    func updateNSView(_ view: ProjectWindowObserverView, context _: Context) {
        configure(view)
        view.ensureCloseGuard()
    }

    static func dismantleNSView(_ view: ProjectWindowObserverView, coordinator _: ()) {
        view.closeGuard.uninstall()
    }

    private func configure(_ view: ProjectWindowObserverView) {
        view.onWillClose = onWillClose
        installWindowActivator? { [weak view] in
            view?.bringWindowForward()
        }
        installWindowMatcher? { [weak view] identity in
            view?.isHosted(in: identity) ?? false
        }
        view.isDocumentEdited = isDocumentEdited
        view.onWindowAttached = onWindowAttached
        view.onBecameKey = onBecameKey
        view.onOcclusionChange = onOcclusionChange
        view.onFullScreenChange = onFullScreenChange
        view.onFrameChange = onFrameChange
        if view.restoresFrame != restoresFrame {
            view.restoresFrame = restoresFrame
        }
        if view.restoresFullScreen != restoresFullScreen {
            view.restoresFullScreen = restoresFullScreen
        }
        if view.closesWindow != closesWindow {
            view.closesWindow = closesWindow
        }
        guard let shouldClose else {
            view.shouldClose = nil
            return
        }
        let closeGuard = view.closeGuard
        view.shouldClose = { [weak closeGuard] in
            shouldClose {
                closeGuard?.closeWithoutAsking()
            }
        }
    }
}
