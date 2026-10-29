import AppKit

/// An offscreen window that reports itself as key and main, so controls, list selections and text draw their
/// active-window colors in snapshots (a real key window would have to be shown on screen).
final class KeyAppearanceWindow: NSWindow {
    override var isKeyWindow: Bool {
        true
    }

    override var isMainWindow: Bool {
        true
    }
}
