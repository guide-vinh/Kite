import CoreGraphics
import Foundation
import LiveCheckCore

/// ATTENTION A8: a real-pointer left click (classic mode only) that answers when its button went up, so a check can
/// time click → result from the moment a control acts (AppKit and SwiftUI buttons act on the mouse-up). As
/// `pointerClick`: the cursor moves there first and goes back home afterwards; the result's poll runs before the
/// cursor goes home (`returnHome`), so the timing has no gap of the harness in it.
extension InputGate {
    /// Moves the real pointer to `point`, presses and releases it; returns the instant of the release.
    func timedPointerClick(at point: CGPoint) async throws -> ContinuousClock.Instant {
        let what = "timed real-pointer click"
        try checkBackground(.pointer(what), name: what)
        guard Self.windowOwner(at: point) == pid else {
            throw InputGateError.elementNotInCopy("\(what): no window of the copy is in front at \(point)")
        }
        try checkFocus()
        try postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
        try checkFocus()
        try postDragPointer(.leftMouseDown, at: point, from: point)
        try await Waiter.pause(Timing.dragEventGap)
        try checkFocus()
        let released = ContinuousClock.now
        try postDragPointer(.leftMouseUp, at: point, from: point)
        return released
    }

    /// The pointer back where the person (or the runner) left it, after a `timedPointerClick`.
    func returnHome(to point: CGPoint?) {
        if let point {
            warpCursor(point)
        }
    }

    /// Where the pointer is now (to give to `returnHome`).
    var pointerLocation: CGPoint? {
        CGEvent(source: nil)?.location
    }
}
