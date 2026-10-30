import AppKit

/// An invisible view in a project window: turns window tabbing off for its window (so ⌘T stays New Terminal Tab and
/// no system tab items compete), calls `onWillClose` when that window is about to close
/// (`NSWindow.willCloseNotification`; a real close, unlike SwiftUI's `onDisappear`, which may also run without one),
/// mirrors `isDocumentEdited` (the close button's dot) and installs the `WindowCloseGuard` that asks before a window
/// with unsaved changes closes.
final class ProjectWindowObserverView: NSView {
    /// Called once per close of the hosting window.
    var onWillClose: (() -> Void)?
    /// The window's document has unsaved changes.
    var isDocumentEdited = false {
        didSet {
            window?.isDocumentEdited = isDocumentEdited
        }
    }

    /// Asked before the window closes; `false` keeps it open (see `WindowCloseGuard`).
    var shouldClose: (@MainActor () -> Bool)? {
        get { closeGuard.shouldClose }
        set { closeGuard.shouldClose = newValue }
    }

    let closeGuard = WindowCloseGuard()
    private weak var observedWindow: NSWindow?

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if let observedWindow, observedWindow !== newWindow {
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.willCloseNotification, object: observedWindow
            )
            closeGuard.uninstall()
            self.observedWindow = nil
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window !== observedWindow else {
            return // Removed from its window, or already observing it.
        }
        window.tabbingMode = .disallowed
        window.isDocumentEdited = isDocumentEdited
        closeGuard.install(on: window)
        observedWindow = window
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: window
        )
    }

    /// Re-installs the close guard if the window's delegate was replaced after the view joined the window.
    func ensureCloseGuard() {
        if let window, !closeGuard.isInstalled {
            closeGuard.install(on: window)
        }
    }

    @objc private func windowWillClose(_: Notification) {
        onWillClose?()
    }
}
