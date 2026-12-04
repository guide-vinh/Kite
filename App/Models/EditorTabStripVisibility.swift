import CoreGraphics
import Foundation

/// Which chips of the overflowing editor strip are out of view (audit 0.1.10 D2): the "»" menu
/// (`EditorTabOverflowMenu`) lists them. A chip counts as shown when it lies within the viewport, give or take
/// `tolerance` (rounding of the scroll offset); one cut at either edge counts as hidden. Pure
/// (`EditorTabStripVisibilityTests`).
enum EditorTabStripVisibility {
    static let tolerance: CGFloat = 1

    /// - Parameters:
    ///   - order: the strip's tabs, in order.
    ///   - frames: each chip's horizontal extent in the viewport's coordinates (0 = the viewport's leading edge); a
    ///     tab without a frame (not laid out yet) is not listed.
    ///   - viewport: the viewport's width.
    static func hidden(order: [UUID], frames: [UUID: ClosedRange<CGFloat>], viewport: CGFloat) -> [UUID] {
        order.filter { id in
            guard let frame = frames[id] else { return false }
            return frame.lowerBound < -tolerance || frame.upperBound > viewport + tolerance
        }
    }
}
