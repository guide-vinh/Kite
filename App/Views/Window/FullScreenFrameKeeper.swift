import AppKit

/// Puts a project window back where it was when it leaves full screen. AppKit restores the frame it saved on entry, but
/// a SwiftUI window sometimes came back at its scene's default size instead (live check N on a 1024 × 768 screen: the
/// 1024 pt window returned 1100 pt wide, `Layout.windowDefaultWidth`, wider than the screen, with every split pane
/// moved). The keeper remembers the frame when full screen starts and sets it again when full screen has ended, now
/// and once more on the next main-actor turn (after SwiftUI's own update), only if the window still is on the screen
/// it left and its frame differs.
@MainActor
final class FullScreenFrameKeeper {
    private weak var window: NSWindow?
    /// The frame and screen when full screen started; `nil` outside full screen.
    private var saved: (frame: NSRect, screen: NSRect)?
    private var observers: [NSObjectProtocol] = []

    /// Observes `window`'s full-screen notifications (replacing an earlier window).
    func observe(_ window: NSWindow) {
        guard window !== self.window else {
            return
        }
        stop()
        self.window = window
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main) {
                [weak self] _ in MainActor.assumeIsolated { self?.willEnter() }
            },
            center.addObserver(forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main) {
                [weak self] _ in MainActor.assumeIsolated { self?.didExit() }
            },
        ]
    }

    /// Stops observing; the remembered frame is forgotten.
    func stop() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        window = nil
        saved = nil
    }

    /// Full screen starts: the frame to come back to.
    func willEnter() {
        guard let window, let screen = window.screen else {
            return
        }
        saved = (window.frame, screen.frame)
    }

    /// Full screen ended: the remembered frame again, if AppKit or SwiftUI did not restore it.
    func didExit() {
        guard let saved else {
            return
        }
        self.saved = nil
        restore(saved)
        Task { @MainActor [weak self] in
            self?.restore(saved)
        }
    }

    private func restore(_ saved: (frame: NSRect, screen: NSRect)) {
        guard let window, !window.styleMask.contains(.fullScreen), window.screen?.frame == saved.screen,
              window.frame != saved.frame
        else {
            return
        }
        window.setFrame(saved.frame, display: true)
    }
}
