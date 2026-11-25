import CoreGraphics
import Foundation

/// 43.8: the gap between the window's zoom button and the editor panel after it (sidebar hidden, rail shown). Pure.
public enum T43Gap {
    /// The gap from the zoom button's trailing edge to the panel's leading edge.
    public static func gap(zoomButton: CGRect, panelLeadingEdge: CGFloat) -> CGFloat {
        panelLeadingEdge - zoomButton.maxX
    }

    /// The gap is at least `minimum`, allowing pixel rounding.
    public static func keeps(_ gap: CGFloat, minimum: CGFloat, tolerance: CGFloat) -> Bool {
        gap >= minimum - tolerance
    }
}
