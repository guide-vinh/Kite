import CoreGraphics
import Foundation

/// Frame decisions of the terminal, window and project checks, on Accessibility frames (global, top-left origin,
/// points). Every comparison allows `Limits.terminalFrameTolerance` for pixel rounding.
public enum TerminalGeometry {
    public static let tolerance = Limits.terminalFrameTolerance

    /// `inner` lies wholly inside `outer` horizontally (a pill shown whole in the strip's viewport).
    public static func isWhole(_ inner: CGRect, in outer: CGRect) -> Bool {
        inner.minX >= outer.minX - tolerance && inner.maxX <= outer.maxX + tolerance
    }

    /// `inner` lies wholly outside `outer` horizontally (a pill scrolled out of view).
    public static func isOutside(_ inner: CGRect, of outer: CGRect) -> Bool {
        inner.maxX <= outer.minX + tolerance || inner.minX >= outer.maxX - tolerance
    }

    /// Indices of the pills that are neither whole nor hidden in the viewport: drawn cut.
    public static func cutPills(_ pills: [CGRect], viewport: CGRect) -> [Int] {
        pills.indices.filter { !isWhole(pills[$0], in: viewport) && !isOutside(pills[$0], of: viewport) }
    }

    /// How many pills show whole in the viewport.
    public static func wholeCount(_ pills: [CGRect], viewport: CGRect) -> Int {
        pills.filter { isWhole($0, in: viewport) }.count
    }

    /// The box ends right below its one row. The rows are read from their text (`rows`), and a keymap row centres
    /// its text in its `Layout.keymapRowHeight` minimum height (`KeymapRowView`), so the room under the text equals
    /// the room above it; the box may add `slack` (the row's divider and the box's edge). A box cut short ends above
    /// the text's bottom; a box taller than its row leaves more room under the text than above it.
    public static func endsRightBelow(box: CGRect, row: CGRect, slack: CGFloat) -> Bool {
        let above = max(row.minY - box.minY, 0)
        return box.maxY >= row.maxY - tolerance && box.maxY <= row.maxY + above + slack + tolerance
    }

    /// The content reaches past the viewport's bottom (so the viewport must scroll to show it).
    public static func overflows(contentMaxY: CGFloat, viewportMaxY: CGFloat) -> Bool {
        contentMaxY > viewportMaxY + tolerance
    }

    /// Two frames are the same within the tolerance (a layout restored exactly).
    public static func same(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) <= tolerance && abs(lhs.minY - rhs.minY) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance && abs(lhs.height - rhs.height) <= tolerance
    }

    /// `later` starts at or after `earlier`'s trailing edge (left-to-right order in a row).
    public static func isAfter(_ later: CGRect, _ earlier: CGRect) -> Bool {
        later.minX >= earlier.maxX - tolerance
    }

    /// `part` covers at least `fraction` of `whole`'s area (the terminal fills the window).
    public static func covers(_ part: CGRect, _ whole: CGRect, fraction: CGFloat) -> Bool {
        let area = whole.width * whole.height
        guard area > 0 else { return false }
        let shared = part.intersection(whole)
        return !shared.isNull && shared.width * shared.height >= area * fraction
    }

    /// The terminal divider was dragged high enough: the bottom panel is taller than `oldMaximum` and the main area
    /// above it kept at least its minimum height (`mainMinimum`) but no more than the tolerance plus `slack` above it.
    public static func dividerStoppedAtMinimum(
        bottomHeight: CGFloat,
        mainHeight: CGFloat,
        oldMaximum: CGFloat,
        mainMinimum: CGFloat,
        slack: CGFloat
    ) -> Bool {
        bottomHeight > oldMaximum && mainHeight >= mainMinimum - tolerance
            && mainHeight <= mainMinimum + slack + tolerance
    }

    /// The rows of a list from the frames of its text-bearing elements: frames whose top edges are within the
    /// tolerance form one row (the union of them), sorted top to bottom. Empty frames are ignored.
    public static func rows(_ frames: [CGRect]) -> [CGRect] {
        var rows: [CGRect] = []
        for frame in frames.filter({ $0.width > 0 && $0.height > 0 }).sorted(by: { $0.minY < $1.minY }) {
            if let last = rows.last, abs(last.minY - frame.minY) <= tolerance {
                rows[rows.count - 1] = last.union(frame)
            } else {
                rows.append(frame)
            }
        }
        return rows
    }

    /// A short readable form for evidence lines.
    public static func describe(_ rect: CGRect) -> String {
        "(\(Int(rect.minX.rounded())),\(Int(rect.minY.rounded())) \(Int(rect.width.rounded()))×"
            + "\(Int(rect.height.rounded())))"
    }
}
