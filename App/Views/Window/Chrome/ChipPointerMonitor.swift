import AppKit

/// The left mouse over one chip, seen by a local event monitor before the window handles it (the events go on
/// untouched, so the chip's own click, double-click and menu still work): a press inside the chip's view, then the
/// first drag event at least `Layout.tabDragStartDistance` away starts the chip's drag (`onDragStart`, once per
/// press). A press outside the view, or a release before that distance, starts nothing. Every step is noted in the
/// Debug-only "dragtabs" trace (`TabDragTrace`).
///
/// Why not SwiftUI's `.onDrag`: in the editor tab band (the window's title-bar row) a real-pointer drag never started
/// it (DT.pointer 12:02 and 12:37: no drag image, no insertion line), so the chip starts an AppKit drag session itself.
@MainActor
final class ChipPointerMonitor {
    private var monitor: Any?
    private var pressedAt: NSPoint?
    /// The timestamp of the mouse-down that pressed the chip (the press's identity), until the next mouse-down.
    private(set) var pressTimestamp: TimeInterval?
    private var started = false
    private let trace: TabDragTrace

    init(trace: TabDragTrace) {
        self.trace = trace
    }

    /// Watches the left mouse over `view` in its window; `onDragStart` gets the drag event that crossed the distance.
    func start(over view: NSView, onDragStart: (@MainActor (NSEvent) -> Void)?) {
        stop()
        trace.note("chip armed")
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self, weak view] event in
            MainActor.assumeIsolated {
                if let self, let view, event.window != nil, event.window === view.window {
                    self.handle(event, over: view, onDragStart: onDragStart)
                }
            }
            return event
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        pressedAt = nil
    }

    /// One left-mouse event in the view's window (`internal` for tests, which feed events without a monitor).
    func handle(_ event: NSEvent, over view: NSView, onDragStart: (@MainActor (NSEvent) -> Void)?) {
        switch event.type {
        case .leftMouseDown:
            let point = event.locationInWindow
            // Only where the chip shows: not a hidden view's, nor the part a scroll view clips (DROPFOCUS).
            let shown = view.isHiddenOrHasHiddenAncestor ? .zero : view.bounds.intersection(view.visibleRect)
            let inside = shown.contains(view.convert(point, from: nil))
            pressedAt = inside ? point : nil
            pressTimestamp = inside ? event.timestamp : nil
            started = false
            if inside {
                trace.note(event.clickCount == 0 ? "mouse down on chip, click count 0" : "mouse down on chip")
            }
        case .leftMouseDragged:
            guard let start = pressedAt, !started else { return }
            let point = event.locationInWindow
            guard hypot(point.x - start.x, point.y - start.y) >= Layout.tabDragStartDistance else { return }
            started = true
            trace.note(onDragStart == nil ? "chip drag past the distance, no source" : "chip drag session start")
            onDragStart?(event)
        case .leftMouseUp:
            if pressedAt != nil {
                trace.note(started ? "mouse up after drag" : "mouse up, no drag")
            }
            pressedAt = nil
        default:
            break
        }
    }
}
