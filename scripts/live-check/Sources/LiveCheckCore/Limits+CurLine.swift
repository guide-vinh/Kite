import CoreGraphics
import Foundation

/// LF.curline (the current-line band).
extension Limits {
    /// Points left of the editor's right edge where each line is sampled: right of every short line's text, left of
    /// an overlay scroller.
    public static let currentLineSampleInset: CGFloat = 60
    /// Per-channel difference (0–255) still counted as the same colour (antialiasing, capture noise).
    public static let currentLineChannelTolerance = 3
}
