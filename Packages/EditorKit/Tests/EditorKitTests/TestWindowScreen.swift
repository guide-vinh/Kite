import AppKit

/// TESTHOSTSCREEN (ADR 2026-12-05-test-host-windows-off-the-main-screen): a test window that must be on screen is
/// shown through `orderFront(_:)`, which puts it off the person's main screen (the primary one, with the menu bar):
/// centred on the largest other screen at its own size, else wholly outside every screen. The frame is set before and
/// again right after ordering (AppKit pulls a titled window back onto a screen when it orders it in), in the same
/// main-actor turn, so nothing is drawn on the main screen. Test-only; the same rule as the app's
/// `TestHostScreenPolicy`, copied per kit because kits do not depend on each other.
enum TestWindowScreen {
    /// The gap between the right edge of all screens and a window put off screen.
    static let offScreenGap: CGFloat = 200

    /// `KITE_TEST_HOST_SCREEN=offscreen` treats the machine as if it had the primary screen only.
    static let environmentVariable = "KITE_TEST_HOST_SCREEN"
    static let offScreenValue = "offscreen"

    /// Shows `window` away from the main screen, as `orderFront(nil)` does or, with `regardless`, as
    /// `orderFrontRegardless()`; never makes it key or activates the app.
    @MainActor
    static func orderFront(_ window: NSWindow, regardless: Bool = false) {
        let forced = ProcessInfo.processInfo.environment[environmentVariable] == offScreenValue
        let screens = NSScreen.screens.map { (frame: $0.frame, visible: $0.visibleFrame) }
        let target = targetFrame(for: window.frame, screens: forced ? Array(screens.prefix(1)) : screens)
        window.setFrame(target, display: false)
        if regardless {
            window.orderFrontRegardless()
        } else {
            window.orderFront(nil)
        }
        if window.frame != target {
            window.setFrame(target, display: false)
        }
    }

    /// `screens` as (frame, visible frame), the primary first, in Cocoa coordinates.
    static func targetFrame(for frame: CGRect, screens: [(frame: CGRect, visible: CGRect)]) -> CGRect {
        let others = screens.dropFirst()
        if let target = others.max(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }) {
            let width = min(frame.width, target.visible.width)
            let height = min(frame.height, target.visible.height)
            return CGRect(
                x: (target.visible.midX - width / 2).rounded(), y: (target.visible.midY - height / 2).rounded(),
                width: width, height: height
            )
        }
        let all = screens.reduce(CGRect.null) { $0.union($1.frame) }
        let origin = all.isNull ? CGPoint.zero : CGPoint(x: all.maxX + offScreenGap, y: all.minY)
        return CGRect(origin: origin, size: frame.size)
    }
}
