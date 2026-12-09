import AppKit

/// A popup card's click catcher behind the card: an empty view over the whole window content, the title-bar row
/// included, that dismisses the card on a mouse-down (`onDismiss`).
///
/// An AppKit view rather than a SwiftUI tap gesture: the window delivers the mouse-down straight to this view, wherever
/// it is, so no tab or `WindowDragView` under it gets the click, and it refuses window moves
/// (`mouseDownCanMoveWindow`), so a press on it in the title-bar row is not taken as a window drag (the root hosting
/// view, which a SwiftUI scrim is hit as, answers yes). The traffic lights stay usable: they live in the title-bar
/// container, outside the content view, and the window's hit test reaches them before anything in the content view
/// (`QuickOpenTopRowHitTests`).
///
/// `behavior` (UX1-05, UX1-06): once the card is no longer presented the view is inert (no hit), also during the
/// card's fade-out; for a card whose outside click passes through (the branch popup, Command History) it is hit only in
/// the title-bar row and on `cutout`, and a local event monitor closes the card on any other mouse-down outside
/// `cardFrame` and leaves the event alone, so it reaches the view under it (`PopupScrimClickRoute`).
final class QuickOpenScrimView: NSView {
    var onDismiss: (() -> Void)?
    var behavior = PopupScrimBehavior()
    /// The card's frame, from the window content's top-leading corner (`QuickOpenCard`).
    var cardFrame: PopupCardFrameHolder?
    /// The undimmed area (the branch button), in the same coordinates.
    var cutout: CGRect?
    private var monitor: Any?

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    /// A click on the scrim of a window that is not key still dismisses: otherwise AppKit only activates the window
    /// with it and, in the title-bar row, handles it as a title-bar click (a double-click there zoomed the window in
    /// the full hosted test run, where the test window is not key).
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let inWindow = superview?.convert(point, to: nil) ?? point
        guard route(atWindowPoint: inWindow) == .closes else {
            return nil
        }
        return super.hitTest(point)
    }

    override func mouseDown(with _: NSEvent) {
        onDismiss?()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            removeMonitor()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil, monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] in
                self?.monitored($0) ?? $0
            }
        }
    }

    /// A mouse-down anywhere in the app: closes a pass-through card on a click outside it, and lets the click go on.
    private func monitored(_ event: NSEvent) -> NSEvent {
        if event.window === window, route(atWindowPoint: event.locationInWindow) == .closesAndPassesThrough {
            onDismiss?()
        }
        return event
    }

    private func route(atWindowPoint point: NSPoint) -> PopupScrimClickRoute {
        guard let content = window?.contentView else {
            return behavior.isActive() ? .closes : .ignored
        }
        let local = content.convert(point, from: nil)
        let fromTop = content.isFlipped ? local : NSPoint(x: local.x, y: content.bounds.height - local.y)
        return PopupScrimClickRoute.route(
            at: fromTop,
            outsideClick: behavior.outsideClick,
            isActive: behavior.isActive(),
            card: cardFrame?.frame,
            cutout: cutout,
            titleRowHeight: window.flatMap { TitlebarGeometry(window: $0)?.rowHeight } ?? 0
        )
    }

    private func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
