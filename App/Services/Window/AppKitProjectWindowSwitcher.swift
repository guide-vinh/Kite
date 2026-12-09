import AppKit

/// `ProjectWindowSwitching` over the real project windows. Each project window registers itself for each of its
/// projects and for its own id (`ProjectWindowView`), the maps hold the windows weakly, so a closed window simply
/// disappears from them. One instance per app, owned by `AppEnvironment`.
@MainActor
final class AppKitProjectWindowSwitcher: ProjectWindowSwitching {
    /// Project URL (its absolute string) → its window, held weakly.
    private let windows = NSMapTable<NSString, NSWindow>.strongToWeakObjects()
    /// Project window id (its UUID string) → its window, held weakly.
    private let windowsByID = NSMapTable<NSString, NSWindow>.strongToWeakObjects()

    /// `window` is the project window `id`.
    func register(_ window: NSWindow, forWindow id: ProjectWindowID) {
        windowsByID.setObject(window, forKey: id.rawValue.uuidString as NSString)
    }

    /// Brings the project window `id` forward (deminiaturized, key, in front). Unknown ids do nothing.
    func bringForward(window id: ProjectWindowID) {
        guard let window = windowsByID.object(forKey: id.rawValue.uuidString as NSString) else {
            return
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
    }

    /// Whether the project window `id` is minimised to the Dock.
    func isMinimized(window id: ProjectWindowID) -> Bool {
        windowsByID.object(forKey: id.rawValue.uuidString as NSString)?.isMiniaturized ?? false
    }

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
        if let sourceWindow = window(for: source), sourceWindow !== targetWindow {
            Self.matchFrame(of: targetWindow, to: sourceWindow)
        }
        targetWindow.makeKeyAndOrderFront(nil)
    }

    /// Moves `target` onto `source`'s frame (UX1-04): nothing when the frames are already equal (no layout, no
    /// terminal resize, so no TUI redraw), and without a synchronous draw otherwise (`display: false`): the window
    /// draws once, as it comes forward. Full-screen windows keep their own frame.
    static func matchFrame(of target: NSWindow, to source: NSWindow) {
        guard !isFullScreen(source), !isFullScreen(target), target.frame != source.frame else {
            return
        }
        target.setFrame(source.frame, display: false)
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
