import CoreGraphics
import Foundation

/// LIVEFREE: how much of the copy's window shows on screen, from the window list's bounds (front to back). A window
/// that is fully covered is "occluded" for AppKit: the Kite terminal then drops its pixels (TerminalGridView
/// visibility), so a screenshot of it by window id shows the terminal blank while SwiftUI views still draw. Sampled on
/// a `Limits.coverageGrid` × `Limits.coverageGrid` grid of points.
public enum WindowCoverage {
    /// The share of sample points of `window` that no rectangle in `above` covers (0 … 1).
    public static func visibleShare(
        of window: CGRect,
        under above: [CGRect],
        grid: Int = Limits.coverageGrid
    ) -> Double {
        guard grid > 0, !window.isEmpty else { return 0 }
        var visible = 0
        for column in 0 ..< grid {
            for row in 0 ..< grid {
                let point = CGPoint(
                    x: window.minX + (Double(column) + 0.5) * window.width / Double(grid),
                    y: window.minY + (Double(row) + 0.5) * window.height / Double(grid)
                )
                if !above.contains(where: { $0.contains(point) }) {
                    visible += 1
                }
            }
        }
        return Double(visible) / Double(grid * grid)
    }

    /// The note a background screenshot carries when the window was fully covered; `nil` when part of it showed.
    public static func coveredNote(visibleShare: Double) -> String? {
        visibleShare > 0 ? nil : "window fully covered by the person's windows: SwiftUI content is current, the "
            + "terminal grid may be blank (it draws only while visible)"
    }
}
