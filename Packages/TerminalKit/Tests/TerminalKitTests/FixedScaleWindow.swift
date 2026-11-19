import AppKit

/// A borderless, never-shown window that reports `scale` as its backing scale (the value SwiftTerm snaps cells to).
/// `deferred: false` gives it its window-server window at once (still never ordered on screen), so AppKit's display
/// cycle runs for its views' layers (brief KE-E fairness probe).
@MainActor
final class FixedScaleWindow: NSWindow {
    private let scale: CGFloat

    init(scale: CGFloat, size: NSSize, deferred: Bool = true) {
        self.scale = scale
        super.init(
            contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: deferred
        )
        isReleasedWhenClosed = false
    }

    override var backingScaleFactor: CGFloat {
        scale
    }
}
