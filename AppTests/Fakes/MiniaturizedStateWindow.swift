import AppKit

/// A window that reports itself miniaturized while `reportsMiniaturized` is set and records `deminiaturize(_:)`
/// without the Dock's animation. TESTHOSTSCREEN: a real `miniaturize(_:)` animates the window to the Dock and back
/// across the person's main screen (the sampler saw it there, 2026-12-05), so tests never miniaturize for real
/// (`scripts/check-app-sources.py`, TestWindowScreen).
final class MiniaturizedStateWindow: NSWindow {
    var reportsMiniaturized = false
    private(set) var deminiaturizeCalls = 0

    convenience init(frame: NSRect) {
        self.init(
            contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
            defer: false
        )
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var isMiniaturized: Bool {
        reportsMiniaturized
    }

    override func deminiaturize(_: Any?) {
        deminiaturizeCalls += 1
        reportsMiniaturized = false
    }
}
