import CoreGraphics
import Foundation

/// The verdict arithmetic of the real-pointer pass (`DT.pointer`): whether the window stayed put, moved by the drag, or
/// a pane got wider by it, within `Limits.dtPointerFrameTolerance` (AX frames are rounded). Pure, tested.
public enum DragPointerFrames {
    /// `after` is `before` (origin and size).
    public static func unchanged(_ before: CGRect, _ after: CGRect, tolerance: CGFloat = Limits.dtPointerFrameTolerance)
        -> Bool
    {
        moved(before, after, by: .zero, tolerance: tolerance)
    }

    /// `after` is `before` moved by `delta` (global top-left coordinates), its size kept.
    public static func moved(
        _ before: CGRect, _ after: CGRect, by delta: CGVector, tolerance: CGFloat = Limits.dtPointerFrameTolerance
    ) -> Bool {
        abs(after.minX - before.minX - delta.dx) <= tolerance && abs(after.minY - before.minY - delta.dy) <= tolerance
            && abs(after.width - before.width) <= tolerance && abs(after.height - before.height) <= tolerance
    }

    /// `after` is `before` made wider by `growth` (a divider dragged right), its leading edge kept.
    public static func widened(
        _ before: CGRect, _ after: CGRect, by growth: CGFloat, tolerance: CGFloat = Limits.dtPointerFrameTolerance
    ) -> Bool {
        abs(after.minX - before.minX) <= tolerance && abs(after.width - before.width - growth) <= tolerance
    }

    /// One line for the evidence: "x,y w×h" rounded.
    public static func describe(_ frame: CGRect?) -> String {
        guard let frame else { return "none" }
        return "\(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))×\(Int(frame.height))"
    }
}
