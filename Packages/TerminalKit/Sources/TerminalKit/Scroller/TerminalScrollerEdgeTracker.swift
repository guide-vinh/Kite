import AppKit

/// Owns the tracking area that tells the overlay scroller whether the pointer is near the host's trailing edge
/// (brief TS). A separate owner, so the host's own mouse handling (SwiftTerm's, the grid's) never sees these events.
/// The area covers the host's visible rect (`.inVisibleRect`, so it follows resizes); "near" is the last
/// `TerminalScrollerLayout.edgeHoverWidth` points.
@MainActor
final class TerminalScrollerEdgeTracker: NSResponder {
    /// Called when the pointer moves onto or off the edge strip.
    var onChange: ((_ isNearEdge: Bool) -> Void)?
    private(set) var isNearEdge = false
    private weak var host: NSView?
    private var area: NSTrackingArea?

    /// Adds the tracking area to `host`.
    func attach(to host: NSView) {
        self.host = host
        let options: NSTrackingArea.Options = [
            .mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect,
        ]
        let area = NSTrackingArea(rect: .zero, options: options, owner: self, userInfo: nil)
        host.addTrackingArea(area)
        self.area = area
    }

    override func mouseEntered(with event: NSEvent) {
        update(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        update(with: event)
    }

    override func mouseExited(with _: NSEvent) {
        set(false)
    }

    /// Whether `point` (host coordinates) is on the edge strip.
    static func isNearEdge(_ point: CGPoint, in bounds: CGRect) -> Bool {
        bounds.contains(point) && point.x >= bounds.maxX - TerminalScrollerLayout.edgeHoverWidth
    }

    private func update(with event: NSEvent) {
        guard let host else {
            return
        }
        set(Self.isNearEdge(host.convert(event.locationInWindow, from: nil), in: host.bounds))
    }

    private func set(_ near: Bool) {
        guard near != isNearEdge else {
            return
        }
        isNearEdge = near
        onChange?(near)
    }
}
