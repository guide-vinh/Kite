import AppKit
import TerminalCore

/// Selection auto-scroll (brief T11 B, TE-IN-09): while a selection drag is above or below the view, a timer
/// (`TerminalKitTiming.selectionAutoScrollInterval`) scrolls the viewport toward the pointer by
/// `TerminalMouseRouter.autoScrollLines` and extends the selection. The timer exists only while the drag is outside
/// the view; it stops when the pointer comes back and on mouse-up.
extension TerminalGridView {
    /// True while the auto-scroll timer runs (read by tests).
    var isAutoScrolling: Bool {
        mouse.autoScrollTimer != nil
    }

    /// Starts or stops the timer for the last drag point.
    func updateAutoScroll() {
        guard let point = mouse.dragPoint, autoScrollDistance(point) != 0 else {
            stopAutoScroll()
            return
        }
        guard mouse.autoScrollTimer == nil else {
            return
        }
        let interval = TerminalKitTiming.selectionAutoScrollInterval / .seconds(1)
        let target = TerminalAutoScrollTarget(view: self)
        let timer = Timer(
            timeInterval: interval, target: target, selector: #selector(TerminalAutoScrollTarget.tick(_:)),
            userInfo: nil, repeats: true
        )
        RunLoop.main.add(timer, forMode: .common)
        mouse.autoScrollTimer = timer
    }

    func stopAutoScroll() {
        mouse.autoScrollTimer?.invalidate()
        mouse.autoScrollTimer = nil
    }

    /// One tick: scrolls toward the pointer and extends the selection to it; stops when the drag ended or the
    /// pointer is back inside.
    func autoScrollTimerDidFire() {
        guard mouse.gesture == .selecting, let point = mouse.dragPoint else {
            stopAutoScroll()
            return
        }
        let distance = autoScrollDistance(point)
        guard distance != 0 else {
            stopAutoScroll()
            return
        }
        let lines = TerminalMouseRouter.autoScrollLines(
            distance: abs(distance), cellHeight: renderer.metrics.cellHeight
        )
        scrollViewport(by: distance > 0 ? lines : -lines)
        extendSelection(to: point)
    }

    /// How far `point` is past the view's edge: positive above the top, negative below the bottom, 0 inside.
    private func autoScrollDistance(_ point: CGPoint) -> CGFloat {
        if point.y < bounds.minY {
            return bounds.minY - point.y
        }
        if point.y > bounds.maxY {
            return bounds.maxY - point.y
        }
        return 0
    }
}
