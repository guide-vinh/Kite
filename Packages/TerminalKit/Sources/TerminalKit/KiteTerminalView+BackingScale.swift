import AppKit

/// SwiftTerm (v1.19.0, `computeFontDimensions`) snaps the cell width to the device-pixel grid of
/// `backingScaleFactor()` once, when the font is set. A view without a window (Kite sets the font right after
/// creating the view) reads `NSScreen.main`, the screen with keyboard focus, and SwiftTerm never measures again when
/// the view moves into a window or the window to a screen of another scale. With a 1× and a 2× display the cell width
/// then depended on where the focus was: at 12.5 pt the "W" advance of 7.73 pt snaps to 8.0 pt at 1× and to 7.5 pt
/// at 2× (step 43 report 10). Setting the same font again makes SwiftTerm measure against the window's scale.
extension KiteTerminalView {
    /// SwiftTerm's cell width for `font` on a display of `scale` device pixels per point: the advance of
    /// `TerminalKitDefaults.cellWidthGlyphName`, rounded to whole device pixels.
    static func snappedCellWidth(of font: NSFont, scale: CGFloat) -> CGFloat {
        (TerminalCellFittedFallback.cellWidth(of: font) * scale).rounded() / scale
    }

    /// The cell width SwiftTerm uses now, in points.
    var currentCellWidth: CGFloat {
        let columns = getTerminal().cols
        return columns > 0 ? getOptimalFrameSize().width / CGFloat(columns) : 0
    }

    /// Re-measures the cells when they were snapped to another scale than the window's. No-op without a window.
    func fitCellsToBackingScale() {
        guard let window else {
            return
        }
        let wanted = Self.snappedCellWidth(of: font, scale: window.backingScaleFactor)
        guard abs(currentCellWidth - wanted) > TerminalKitDefaults.cellWidthTolerance else {
            return
        }
        font = font
    }
}
