import CoreGraphics
import Foundation

/// Sizes, durations and the symbol of the "new output below" pill (brief KX-05; CLAUDE.md §4).
enum TerminalNewOutputLayout {
    /// Distance of the pill from the view's bottom edge, and the smallest distance from its sides. The overlay
    /// scroller's width is kept clear on both sides as well, so the centred pill never covers the scroller.
    static let margin: CGFloat = 10
    /// Space between the pill and the image paste hint when both show (the pill moves above the hint).
    static let hintSpacing: CGFloat = 6
    /// Padding between the capsule's edge and its content, and the space between the label and the arrow.
    static let horizontalPadding: CGFloat = 12
    static let verticalPadding: CGFloat = 5
    static let arrowSpacing: CGFloat = 4
    /// The capsule's inner edge (as the paste hint's card).
    static let borderWidth: CGFloat = 1
    /// The arrow after the label: an SF Symbol at the label's point size.
    static let arrowSymbol = "arrow.down"
    /// How long the pill takes to fade in (none with Reduce Motion). It hides at once.
    static let fadeInDuration: TimeInterval = 0.15
}
