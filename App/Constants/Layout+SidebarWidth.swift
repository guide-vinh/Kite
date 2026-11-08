import CoreGraphics

/// The sidebar's width limits at a UI text size (ADR 0036). `Layout.sidebarDefaultWidth` and `sidebarMinWidth` are
/// the Medium values; the maximum and a stored width do not scale.
extension Layout {
    /// The narrowest the sidebar can be at `scale`: it follows the text size upward only (220 at Small and Medium, so
    /// the Vietnamese navigator keeps its room; 253 at Large, 286 at Extra Large).
    static func sidebarMinimumWidth(at scale: UIScale) -> Double {
        Double(scale.lengthUpward(ScalableLength(CGFloat(sidebarMinWidth))))
    }

    /// The sidebar's default width at `scale`: the scaled Medium default, within the scaled minimum and the maximum.
    static func sidebarDefaultWidth(at scale: UIScale) -> Double {
        let scaled = Double(scale.length(ScalableLength(CGFloat(sidebarDefaultWidth))))
        return min(max(scaled, sidebarMinimumWidth(at: scale)), sidebarMaxWidth)
    }
}
