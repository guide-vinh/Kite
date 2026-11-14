import AppKit
@testable import TerminalKit
import Testing

/// Checks that the failed-command bars (`TerminalFailureMarkView`, FR-TERM-24) are drawn whole in a captured window
/// (step 49 fix round 1 item 3): the bars sit outside their terminal view's bounds, so any ancestor that clips
/// (`clipsToBounds`, a layer mask, a clip view) would cut them.
@MainActor
enum TerminalFailureMarkGeometry {
    /// A captured pixel counts as the bar's red when red clearly dominates (systemRed in light, dark and Increase
    /// Contrast is about (1, 0.2–0.3, 0.2–0.3)).
    private static let minimumRed: CGFloat = 0.6
    private static let maximumGreenBlue: CGFloat = 0.5
    /// Pixel rows / columns at the bar's edges skipped (anti-aliasing of the rounded ends).
    private static let edgePixels = 1

    /// For every mark of `markView`: the bar rect lies inside the bounds of the mark view, of every ancestor up to
    /// `frameView` that clips, and of `frameView`; and in `image` (a capture of `frameView`) every pixel row of the
    /// bar's middle column is red.
    static func expectBarsDrawnWhole(
        of markView: TerminalFailureMarkView, in image: NSBitmapImageRep, frameView: NSView, label: String
    ) {
        #expect(!markView.marks.isEmpty, "\(label): no marks to check")
        #expect(!markView.isHidden, "\(label): the marks are hidden")
        for mark in markView.marks {
            let bar = markView.barRect(for: mark)
            #expect(bar.width > 0 && bar.height > 0, "\(label): empty bar for exit \(mark.exitStatus)")
            #expect(markView.bounds.contains(bar), "\(label): the bar leaves its own view")
            expectNoAncestorClips(bar, of: markView, upTo: frameView, label: label)
            expectRedPixels(of: markView.convert(bar, to: frameView), in: image, frameView: frameView, label: label)
        }
    }

    /// `view`'s layer tree rendered as the window server composites it (`CALayer.render(in:)`: sublayers outside
    /// their parent's bounds are drawn unless a layer masks them), at `scale` pixels per point; nil without a layer.
    static func layerComposite(of view: NSView, scale: CGFloat) -> NSBitmapImageRep? {
        view.window?.displayIfNeeded()
        guard let layer = view.layer,
              let context = CGContext(
                  data: nil, width: Int(view.bounds.width * scale), height: Int(view.bounds.height * scale),
                  bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else {
            return nil
        }
        context.scaleBy(x: scale, y: scale)
        layer.render(in: context)
        return context.makeImage().map(NSBitmapImageRep.init(cgImage:))
    }

    private static func expectNoAncestorClips(
        _ bar: CGRect,
        of markView: NSView,
        upTo frameView: NSView,
        label: String
    ) {
        var ancestor = markView.superview
        while let view = ancestor {
            let rect = markView.convert(bar, to: view)
            let clips = view.clipsToBounds || view.layer?.masksToBounds == true || view is NSClipView
            if clips || view === frameView {
                #expect(
                    view.bounds.insetBy(dx: -0.5, dy: -0.5).contains(rect),
                    "\(label): \(type(of: view)) clips the bar \(rect) to \(view.bounds)"
                )
            }
            if view === frameView {
                return
            }
            ancestor = view.superview
        }
        Issue.record("\(label): the mark view is not inside the captured window")
    }

    /// Every pixel row of the bar's middle column, edges skipped, is red in `image`.
    private static func expectRedPixels(of rect: CGRect, in image: NSBitmapImageRep, frameView: NSView, label: String) {
        let scaleX = CGFloat(image.pixelsWide) / frameView.bounds.width
        let scaleY = CGFloat(image.pixelsHigh) / frameView.bounds.height
        let top = frameView.isFlipped ? rect.minY : frameView.bounds.height - rect.maxY
        let column = Int((rect.midX * scaleX).rounded(.down))
        let firstRow = Int((top * scaleY).rounded(.up)) + edgePixels
        let lastRow = Int(((top + rect.height) * scaleY).rounded(.down)) - 1 - edgePixels
        #expect(lastRow > firstRow, "\(label): bar too short to sample")
        var notRed: [Int] = []
        for row in max(firstRow, 0) ... max(lastRow, firstRow) {
            guard let color = image.colorAt(x: column, y: row)?.usingColorSpace(.sRGB),
                  color.redComponent >= minimumRed,
                  color.greenComponent <= maximumGreenBlue,
                  color.blueComponent <= maximumGreenBlue
            else {
                notRed.append(row)
                continue
            }
        }
        #expect(notRed.isEmpty, "\(label): bar \(rect) not drawn at pixel rows \(notRed) of column \(column)")
    }
}
