import CoreGraphics
import Foundation

/// When a drag with the real pointer may run (DRAGTABS `DT.move`): an AppKit drag-and-drop session follows the HID
/// pointer, so a PID-posted drag cannot start one and the check has to move the real cursor. It runs only while the
/// person at the Mac has been idle `Timing.pointerDragMinimumIdle` and the windows under both ends are the copy's;
/// it stops as soon as the cursor is somewhere it did not put it (someone took the mouse). Pure, tested.
public enum PointerDragPolicy {
    /// Why the drag may not start, or `nil` when it may.
    public static func refusal(
        idleSeconds: Double, startOwner: Int32?, endOwner: Int32?, copy: Int32,
        minimumIdle: Duration = Timing.pointerDragMinimumIdle
    ) -> String? {
        let needed = Double(minimumIdle.components.seconds)
        if idleSeconds < needed {
            return "the Mac was used \(Int(idleSeconds)) s ago (a pointer drag needs \(Int(needed)) s idle)"
        }
        guard startOwner == copy, endOwner == copy else {
            return "a window of another app is under the drag's path"
        }
        return nil
    }

    /// Whether the cursor at `actual` was moved by someone else since the drag put it at `expected`.
    public static func wasTaken(expected: CGPoint, actual: CGPoint, tolerance: CGFloat = Limits.pointerDragTolerance)
        -> Bool
    {
        abs(expected.x - actual.x) > tolerance || abs(expected.y - actual.y) > tolerance
    }
}
