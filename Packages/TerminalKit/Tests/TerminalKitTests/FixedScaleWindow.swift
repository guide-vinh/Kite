import AppKit

/// A borderless, never-shown window that reports `scale` as its backing scale (the value SwiftTerm snaps cells to).
@MainActor
final class FixedScaleWindow: NSWindow {
    private let scale: CGFloat

    init(scale: CGFloat, size: NSSize) {
        self.scale = scale
        super.init(
            contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: true
        )
        isReleasedWhenClosed = false
    }

    override var backingScaleFactor: CGFloat {
        scale
    }
}
