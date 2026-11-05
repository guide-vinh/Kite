import AppKit

/// `ProjectWindowSwitching` over the real project windows. Each project window registers itself
/// (`ProjectWindowObserver`), the map holds the windows weakly, so a closed window simply disappears from it. One
/// instance per app, owned by `AppEnvironment`.
@MainActor
final class AppKitProjectWindowSwitcher: ProjectWindowSwitching {
    /// Project URL (its absolute string) → its window, held weakly.
    private let windows = NSMapTable<NSString, NSWindow>.strongToWeakObjects()

    /// `window` shows the project at `url` (repeated registration of the same pair is harmless).
    func register(_ window: NSWindow, for url: URL) {
        windows.setObject(window, forKey: Self.key(url))
    }

    /// The project at `url` closed.
    func unregister(_ url: URL) {
        windows.removeObject(forKey: Self.key(url))
    }

    /// The registered window of `url`, if it still exists.
    func window(for url: URL) -> NSWindow? {
        windows.object(forKey: Self.key(url))
    }

    func bringForward(_ target: URL, matchingFrameOf source: URL) {
        guard let targetWindow = window(for: target) else {
            return
        }
        if targetWindow.isMiniaturized {
            targetWindow.deminiaturize(nil)
        }
        if let sourceWindow = window(for: source), sourceWindow !== targetWindow,
           !Self.isFullScreen(sourceWindow), !Self.isFullScreen(targetWindow)
        {
            targetWindow.setFrame(sourceWindow.frame, display: true)
        }
        targetWindow.makeKeyAndOrderFront(nil)
    }

    func requestClose(_ url: URL) {
        window(for: url)?.performClose(nil)
    }

    private static func isFullScreen(_ window: NSWindow) -> Bool {
        window.styleMask.contains(.fullScreen)
    }

    private static func key(_ url: URL) -> NSString {
        url.absoluteString as NSString
    }
}
