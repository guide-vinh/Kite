import AppKit
import SwiftTerm
import TerminalCore

/// The overlay scroller on the SwiftTerm view (brief TS).
extension KiteTerminalView {
    /// SwiftTerm's own scrollers in the view (one, added by its `setupScroller()`); never Kite's.
    var swiftTermScrollers: [NSScroller] {
        subviews.compactMap { $0 as? NSScroller }.filter { $0 !== overlayScroller }
    }

    /// Hides SwiftTerm's scroller (its `reservedScrollerWidth` is 0 only while that scroller `isHidden`), attaches
    /// Kite's, and re-applies the frame so SwiftTerm recomputes the columns over the full width.
    func installOverlayScroller() {
        for scroller in swiftTermScrollers {
            scroller.isHidden = true
        }
        overlayScroller.backgroundLuma = { [weak self] in
            self.flatMap { Self.luma(of: $0.nativeBackgroundColor) }
        }
        overlayScroller.onKnobMove = { [weak self] position in
            self?.scroll(toPosition: position)
        }
        overlayScroller.attach(to: self)
        isOverlayScrollerReady = true
        if !frame.size.equalTo(.zero) {
            setFrameSize(frame.size)
        }
        updateOverlayScroller()
    }

    /// Hands SwiftTerm's current scroll values to the overlay scroller (no reveal).
    func updateOverlayScroller() {
        guard isOverlayScrollerReady else {
            return
        }
        overlayScroller.update(.swiftTerm(
            canScroll: canScroll, scrollPosition: scrollPosition, thumbSize: scrollThumbsize
        ))
    }

    /// The brightness (0 … 1) of `color` in sRGB, or nil when it has no sRGB form (a pattern colour).
    static func luma(of color: NSColor) -> Double? {
        guard let srgb = color.usingColorSpace(.sRGB) else {
            return nil
        }
        func channel(_ value: CGFloat) -> UInt8 {
            UInt8((min(max(value, 0), 1) * TerminalRGB.channelMax).rounded())
        }
        return TerminalRGB(
            red: channel(srgb.redComponent), green: channel(srgb.greenComponent), blue: channel(srgb.blueComponent)
        ).luma
    }
}
