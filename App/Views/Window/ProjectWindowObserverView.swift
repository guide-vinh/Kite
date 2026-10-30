import AppKit

/// An invisible view in a project window: turns window tabbing off for its window (so ⌘T stays New Terminal Tab and
/// no system tab items compete) and calls `onWillClose` when that window is about to close
/// (`NSWindow.willCloseNotification`). A real close, unlike SwiftUI's `onDisappear`, which may also run without one.
final class ProjectWindowObserverView: NSView {
    /// Called once per close of the hosting window.
    var onWillClose: (() -> Void)?
    private weak var observedWindow: NSWindow?

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if let observedWindow, observedWindow !== newWindow {
            NotificationCenter.default.removeObserver(
                self, name: NSWindow.willCloseNotification, object: observedWindow
            )
            self.observedWindow = nil
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window !== observedWindow else {
            return // Removed from its window, or already observing it.
        }
        window.tabbingMode = .disallowed
        observedWindow = window
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification,
            object: window
        )
    }

    @objc private func windowWillClose(_: Notification) {
        onWillClose?()
    }
}
