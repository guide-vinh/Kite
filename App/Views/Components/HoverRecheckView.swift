import AppKit

/// Re-evaluates a view's hover from where the pointer is now (UX1-08). SwiftUI's `onHover` follows pointer movement
/// only: when a close or a stage slides another tab or row under a still pointer, that one stays "not hovered", so its
/// close button or row actions are not hit-testable and the second click selects instead. This view sits behind the
/// hovered view (same frame), takes no click, and answers from the pointer's current location when `recheck(after:)`
/// is asked (the strip or list changed), at once and again after the content's move has settled. Never on its own: a
/// view just built (a render, a window opening) keeps the hover SwiftUI gives it.
final class HoverRecheckView: NSView {
    /// The pointer in this window's coordinates, or `nil` while it is not over this window (another window or a menu
    /// is in front there). Tests give a fake one.
    var pointerInWindow: @MainActor (NSWindow) -> NSPoint? = HoverRecheckView.systemPointer
    /// Hears every re-evaluation: `true` while the pointer is over the visible part of this view.
    var onResult: @MainActor (Bool) -> Void = { _ in }

    private var pending: Task<Void, Never>?
    private var exitWatch: NSTrackingArea?

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            pending?.cancel()
            watchForExit(false)
        }
    }

    /// Whether the pointer is over the visible part of this view now; `nil` outside a window.
    func pointerIsInside() -> Bool? {
        guard let window else {
            return nil
        }
        guard let point = pointerInWindow(window) else {
            return false
        }
        // Views do not clip to their bounds (macOS 14), so `visibleRect` alone may reach past them.
        return bounds.intersection(visibleRect).contains(convert(point, from: nil))
    }

    /// Re-evaluates on the next turn of the main loop (the new layout is in place) and, when `settle` is not zero,
    /// again once the content's move animation has ended. A newer request replaces one still waiting.
    func recheck(after settle: Duration) {
        pending?.cancel()
        pending = Task { @MainActor [weak self] in
            guard !Task.isCancelled else {
                return // Replaced before it ran.
            }
            self?.report()
            guard settle > .zero else {
                return
            }
            do {
                try await Task.sleep(for: settle)
            } catch {
                return // Cancelled: a newer change rechecks instead, or the view left its window.
            }
            self?.report()
        }
    }

    /// The pointer leaving this view after a recheck said "inside" (review B-m5): AppKit never sent an enter there, so
    /// SwiftUI's `onHover` may miss the exit and leave the close button or the row actions shown.
    override func mouseExited(with _: NSEvent) {
        watchForExit(false)
        onResult(false)
    }

    /// Only the exit watch's own enter, which carries nothing to do.
    override func mouseEntered(with _: NSEvent) {}

    private func report() {
        if let inside = pointerIsInside() {
            watchForExit(inside)
            onResult(inside)
        }
    }

    /// While a recheck says "inside", a tracking area that assumes so sends this view the exit, on the next move out.
    private func watchForExit(_ inside: Bool) {
        if let exitWatch {
            removeTrackingArea(exitWatch)
            self.exitWatch = nil
        }
        guard inside else {
            return
        }
        let options: NSTrackingArea.Options = [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .assumeInside]
        let area = NSTrackingArea(rect: .zero, options: options, owner: self, userInfo: nil)
        addTrackingArea(area)
        exitWatch = area
    }

    /// The exit watch, while one is set (tests).
    var isWatchingForExit: Bool {
        exitWatch.map(trackingAreas.contains) ?? false
    }

    /// The real pointer, when this window is the one under it.
    private static func systemPointer(in window: NSWindow) -> NSPoint? {
        let screenPoint = NSEvent.mouseLocation
        let front = NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: 0)
        guard front == window.windowNumber else {
            return nil
        }
        return window.convertPoint(fromScreen: screenPoint)
    }
}
