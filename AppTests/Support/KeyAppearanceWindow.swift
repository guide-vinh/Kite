import AppKit

/// An offscreen window that reports itself as key and main, so controls, list selections and text draw their
/// active-window colors in snapshots (a real key window would have to be shown on screen). When a test orders it on
/// screen, it is constrained to `SnapshotScreen` rather than to the machine's screen (step 41b).
final class KeyAppearanceWindow: NSWindow {
    override var isKeyWindow: Bool {
        true
    }

    override var isMainWindow: Bool {
        true
    }

    override func constrainFrameRect(_ frameRect: NSRect, to _: NSScreen?) -> NSRect {
        SnapshotScreen.constrain(frameRect)
    }
}
