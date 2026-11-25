import CoreGraphics
import Foundation

/// Frame decisions of the editor-group checks, on Accessibility frames (global screen points, top-left origin).
public enum EditorGeometry {
    /// `inner` lies inside `outer`, allowing `EditorLimits.frameTolerance` points of rounding on every side.
    public static func contains(_ outer: CGRect, _ inner: CGRect) -> Bool {
        let tolerance = EditorLimits.frameTolerance
        return inner.minX >= outer.minX - tolerance && inner.minY >= outer.minY - tolerance
            && inner.maxX <= outer.maxX + tolerance && inner.maxY <= outer.maxY + tolerance
    }

    /// A text range laid out with (almost) no width or height: hidden by a fold.
    public static func isHidden(_ rect: CGRect) -> Bool {
        rect.width < EditorLimits.hiddenExtent || rect.height < EditorLimits.hiddenExtent
    }

    /// A line laid out over more than one line height: wrapped.
    public static func isWrapped(_ line: CGRect, singleLineHeight: CGFloat) -> Bool {
        singleLineHeight > 0 && line.height >= singleLineHeight * EditorLimits.wrappedHeightFactor
    }

    /// No part of `text` lies left of `edge` (the line-number column's right edge).
    public static func isRight(of edge: CGFloat, _ text: CGRect) -> Bool {
        text.minX >= edge - EditorLimits.frameTolerance
    }

    public static func center(_ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    /// The point of a posted click on the fold marker of the line laid out at `line`, in the gutter `gutter`.
    public static func foldMarkerPoint(gutter: CGRect, line: CGRect) -> CGPoint {
        CGPoint(x: gutter.maxX - EditorLimits.foldMarkerInset, y: line.midY)
    }

    /// Readable frame for evidence: "x 10 y 20 w 300 h 16".
    public static func describe(_ rect: CGRect) -> String {
        "x \(Int(rect.minX.rounded())) y \(Int(rect.minY.rounded())) w \(Int(rect.width.rounded())) h "
            + "\(Int(rect.height.rounded()))"
    }
}
