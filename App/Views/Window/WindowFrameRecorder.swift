import AppKit

/// Remembers a project window's frame and puts a restored window back there (STATEFIX). It reports the frame
/// (`onChange`) each time the window stops moving or resizing outside full screen and while it is on screen (not
/// minimised); full screen keeps the frame it had before (`FullScreenFrameKeeper` puts the window back there).
/// `restore(_:)` sets the remembered frame once, placed on a screen that is still there (`WindowFrame.placed`), now and
/// once more on the next main-actor turn (after SwiftUI's own first layout, which may set the scene's default size).
@MainActor
final class WindowFrameRecorder {
    /// Called with the window's frame after a move or resize outside full screen.
    var onChange: (@MainActor (WindowFrame) -> Void)?
    private weak var window: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var hasRestored = false

    /// Observes `window`'s moves and resizes (replacing an earlier window).
    func observe(_ window: NSWindow) {
        guard window !== self.window else {
            return
        }
        stop()
        self.window = window
        let center = NotificationCenter.default
        let names = [
            NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification,
        ]
        observers = names.map { name in
            center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.windowChanged() }
            }
        }
    }

    /// Stops observing.
    func stop() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        window = nil
    }

    /// Puts the window at `frame` (once per recorder); a window in full screen, or a frame on no screen, is left alone.
    func restore(_ frame: WindowFrame) {
        guard !hasRestored, window != nil else {
            return
        }
        hasRestored = true
        apply(frame)
        Task { @MainActor [weak self] in
            self?.apply(frame)
        }
    }

    private func apply(_ frame: WindowFrame) {
        guard let window, !window.styleMask.contains(.fullScreen) else {
            return
        }
        let screens = NSScreen.screens.map(\.visibleFrame)
        guard let placed = frame.placed(on: screens, minimum: window.minSize), placed != window.frame else {
            return
        }
        window.setFrame(placed, display: true)
    }

    private func windowChanged() {
        guard let window, window.isVisible, !window.isMiniaturized, !window.inLiveResize,
              !window.styleMask.contains(.fullScreen)
        else {
            return
        }
        onChange?(WindowFrame(window.frame))
    }
}
