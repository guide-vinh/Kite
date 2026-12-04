import CoreGraphics
import Foundation

/// SPLIT: the editor area read by Accessibility as its tab bands ("Editor tabs" groups) left to right, each with the
/// file names of its chips. Pure judgements of the `SP.*` checks.
public enum SplitPanes {
    /// `left` only in the first of two bands, `right` only in the second.
    public static func isSplit(_ panes: [[String]], left: String, right: String) -> Bool {
        guard panes.count == 2 else { return false }
        return panes[0].contains(left) && !panes[0].contains(right)
            && panes[1].contains(right) && !panes[1].contains(left)
    }

    /// One band holding every one of `files`.
    public static func isJoined(_ panes: [[String]], files: [String]) -> Bool {
        panes.count == 1 && files.allSatisfy(panes[0].contains)
    }

    /// The bands as evidence: "[a, b] | [c]", or "no band".
    public static func describe(_ panes: [[String]]) -> String {
        panes.isEmpty ? "no band" : panes.map { "[\($0.joined(separator: ", "))]" }.joined(separator: " | ")
    }

    /// Where a dragged tab lands to open the right pane: `Limits.splitEdgeDropFraction` across the band's width (the
    /// band spans the unsplit editor area), `Limits.splitEdgeDropDepth` of the way from the band's bottom to
    /// `contentBottom` (below the band, so the band itself does not take the drop). `nil` without room below the band.
    public static func edgeDropPoint(band: CGRect, contentBottom: CGFloat) -> CGPoint? {
        guard contentBottom > band.maxY else { return nil }
        return CGPoint(
            x: band.minX + band.width * Limits.splitEdgeDropFraction,
            y: band.maxY + (contentBottom - band.maxY) * Limits.splitEdgeDropDepth
        )
    }
}
