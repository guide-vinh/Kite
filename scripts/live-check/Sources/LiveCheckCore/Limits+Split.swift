import CoreGraphics
import Foundation

/// Distances of the SPLIT checks (`SP.edge`).
public extension Limits {
    /// Where across the editor area a tab is dropped to open the right pane: this share of its width (inside the right
    /// edge drop zone, which takes the area's last quarter).
    static let splitEdgeDropFraction: CGFloat = 0.9
    /// Where down the editor area, below its tab band, the edge drop lands: this share of the height between the
    /// band's bottom and the area's bottom.
    static let splitEdgeDropDepth: CGFloat = 0.5
}
