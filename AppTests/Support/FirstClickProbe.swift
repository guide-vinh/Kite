import AppKit
import Testing

/// What a window does with the click that would activate it (UX1-12): the view its real hit test returns (from the
/// frame view, title-bar row included) and whether that view takes the click (`acceptsFirstMouse`), plus one click
/// through `NSApp.sendEvent`. The test app is never active, so to AppKit every click there is such a click: a view
/// that does not accept the first mouse never gets it.
@MainActor
enum FirstClickProbe {
    /// How long the synthetic mouse button stays down.
    private static let pressDuration: TimeInterval = 0.05

    static func hit(at point: NSPoint, in window: NSWindow) -> NSView? {
        let frameView = window.contentView?.superview ?? window.contentView
        return frameView?.hitTest(frameView?.superview?.convert(point, from: nil) ?? point)
    }

    /// Whether the view hit at window point `point` takes the activating click.
    static func takesFirstClick(at point: NSPoint, in window: NSWindow) throws -> Bool {
        let view = try #require(hit(at: point, in: window), "something is hit at \(point)")
        return try view.acceptsFirstMouse(for: event(.leftMouseDown, at: point, in: window))
    }

    /// One click at window point `point`: its mouse-up is queued first (it ends the tracking loop a mouse-down may
    /// start), then the mouse-down goes through `NSApp.sendEvent`, as AppKit delivers a real one.
    static func click(at point: NSPoint, in window: NSWindow) throws {
        let pressed = ProcessInfo.processInfo.systemUptime
        try window.postEvent(event(.leftMouseUp, at: point, in: window, time: pressed + pressDuration), atStart: false)
        try NSApp.sendEvent(event(.leftMouseDown, at: point, in: window, time: pressed))
    }

    /// The first view of type `T` under `root` (breadth first) that `matches`.
    static func view<T: NSView>(of _: T.Type, under root: NSView?, where matches: (T) -> Bool = { _ in true }) -> T? {
        var pending = root.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T, matches(match) {
                return match
            }
            pending += view.subviews
        }
        return nil
    }

    /// Every view of type `T` under `root`.
    static func views<T: NSView>(of _: T.Type, under root: NSView?) -> [T] {
        var found: [T] = []
        var pending = root.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T {
                found.append(match)
            }
            pending += view.subviews
        }
        return found
    }

    /// The centre of `view` in window coordinates.
    static func centre(of view: NSView) -> NSPoint {
        let frame = view.convert(view.bounds, to: nil)
        return NSPoint(x: frame.midX, y: frame.midY)
    }

    /// The centre of row `row` of `outline` in window coordinates.
    static func centre(ofRow row: Int, in outline: NSOutlineView) -> NSPoint {
        let rect = outline.rect(ofRow: row)
        return outline.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
    }

    private static func event(
        _ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow,
        time: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: time,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
            pressure: type == .leftMouseDown ? 1 : 0
        ))
    }
}
