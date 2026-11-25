import AppKit
import TerminalCore

/// Where the ⌘-hover underline of a path link goes on the SwiftTerm view (step 50 X4b, FR-TERM-55;
/// `KiteTerminalPathHover`): under each visible cell range, at the terminal font's underline position, as thick as
/// its underline (one device pixel at least), as the Kite engine draws it.
extension KiteTerminalView {
    /// Looks up the hovered path again after output, a scroll or a resize, while ⌘ is held.
    func refreshPathHover() {
        guard pathHover.isCommandHeld || pathHover.hovered != nil || pathHover.hoveredImage != nil else {
            return
        }
        pathHover.refresh()
    }

    /// The underline rects (view coordinates, not flipped) of the visible parts of `ranges` (absolute buffer rows).
    func underlineRects(of ranges: [Range<TerminalTextPosition>]) -> [CGRect] {
        guard let (cellWidth, cellHeight) = cellSize else {
            return []
        }
        let terminal = getTerminal()
        let top = terminal.getTopVisibleRow()
        let scale = window?.backingScaleFactor ?? TerminalRenderLayout.defaultBackingScale
        let thickness = max(font.underlineThickness, TerminalRenderLayout.minimumLineDevicePixels / scale)
        // `underlinePosition` is the line's centre, negative below the baseline; SwiftTerm's baseline sits `descender`
        // above the cell's bottom (`descender` is negative).
        let centre = max(-font.descender + font.underlinePosition, thickness / 2)
        return ranges.compactMap { range in
            let row = range.lowerBound.line - top
            let span = range.upperBound.column - range.lowerBound.column
            guard row >= 0, row < terminal.rows, span > 0 else {
                return nil
            }
            let bottom = frame.height - CGFloat(row + 1) * cellHeight
            return CGRect(
                x: CGFloat(range.lowerBound.column) * cellWidth, y: bottom + centre - thickness / 2,
                width: CGFloat(span) * cellWidth, height: thickness
            )
        }
    }
}
