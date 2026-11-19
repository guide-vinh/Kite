import AppKit
@testable import TerminalKit
import Testing

/// A press, drags and a release as separate steps (brief KE-A), so a test can feed output while the button is down.
extension GridMouseHarness {
    func press(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDown(with: mouseEvent(.leftMouseDown, column: column, row: row, modifiers: modifiers))
    }

    func dragTo(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDragged(with: mouseEvent(.leftMouseDragged, column: column, row: row, modifiers: modifiers))
    }

    func release(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseUp(with: mouseEvent(.leftMouseUp, column: column, row: row, modifiers: modifiers))
    }

    /// Moves the view's clock forward (fix round 1), so a test passes a delay without sleeping.
    func advanceClock(by duration: Duration) {
        let earlier = view.currentTime
        view.currentTime = { earlier() + duration }
    }

    /// The selection check delay passes with no frame: the clock moves on and the pending check's timer fires.
    func passSelectionCheckDelay() {
        advanceClock(by: TerminalKitTiming.selectionOutputCheckDelay)
        view.selectionCheckTimerDidFire()
    }
}
