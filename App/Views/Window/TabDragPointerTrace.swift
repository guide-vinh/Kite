import AppKit

/// Debug-only: whether the left mouse reaches the app over a chip (`TabDragTrace`, category "dragtabs"): a press on
/// the view, its first drag event and its release, seen by a local event monitor (the events go on untouched).
/// Release builds watch nothing.
@MainActor
final class TabDragPointerTrace {
    private var monitor: Any?
    private var pressed = false
    private var dragged = false

    func start(over view: NSView) {
        #if DEBUG
            stop()
            let trace = TabDragTrace(subsystem: Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName)
            let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
            monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self, weak view] event in
                if let view, let self, event.window === view.window {
                    self.seen(event, over: view, trace: trace)
                }
                return event
            }
        #endif
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func seen(_ event: NSEvent, over view: NSView, trace: TabDragTrace) {
        switch event.type {
        case .leftMouseDown:
            pressed = view.bounds.contains(view.convert(event.locationInWindow, from: nil))
            dragged = false
            if pressed {
                trace.note(event.clickCount == 0 ? "mouse down on chip, click count 0" : "mouse down on chip")
            }
        case .leftMouseDragged where pressed && !dragged:
            dragged = true
            trace.note("first mouse dragged from chip")
        case .leftMouseUp where pressed:
            pressed = false
            trace.note(dragged ? "mouse up after drag" : "mouse up, no drag event")
        default:
            break
        }
    }
}
