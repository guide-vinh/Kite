import CoreGraphics
import Foundation

/// F1HARNESS: the moves a hand makes onto a point before it presses there. A single posted mouseMoved on the point
/// itself (no motion) was not delivered to Kite's terminal after a Finder round trip (F1BISECT2: hosted runs
/// 48515525809, 48519518235), so the terminal never started its hover check and a folder path click opened nothing.
/// The pointer comes from `Limits.pointerApproachOffset` away in `Limits.pointerApproachSteps` moves; the caller then
/// moves onto the point itself, so every move has real motion. Pure, tested.
public enum PointerApproach {
    /// The moves before the last one onto `point`: from `offset` away, each nearer, none on `point`. At least one.
    public static func points(
        to point: CGPoint, offset: CGVector = Limits.pointerApproachOffset, steps: Int = Limits.pointerApproachSteps
    ) -> [CGPoint] {
        let count = max(steps, 1)
        return (0 ..< count).map { index in
            let remaining = CGFloat(count - index) / CGFloat(count)
            return CGPoint(x: point.x + offset.dx * remaining, y: point.y + offset.dy * remaining)
        }
    }
}
