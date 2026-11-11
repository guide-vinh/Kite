import CoreGraphics

/// A light straight line of the technical line symbols `⎸ ⎹ ⎺ ⎻ ⎼ ⎽ ⎾ ⎿` (U+23B8–U+23BF, TE-REN-03), which fonts
/// draw short of the cell (Apple Symbols' `⎿` stops at the cap height). The line runs to the bottom or right edge
/// of the cell; it lies on the centre line box drawing uses, so `⎿` under a `│` joins it, or at a fixed place across.
struct TerminalBoxRule: Sendable, Equatable {
    /// A horizontal line (else vertical).
    let isHorizontal: Bool
    /// Where the line lies across the cell, in eighths from the top or left edge (0) to the bottom or right edge
    /// (`TerminalBoxLayout.eighths`), kept inside the cell; nil on the centre line.
    let eighths: Int?
    /// The line starts on the centre line instead of the top or left edge (the arm of a corner).
    let fromCentre: Bool

    /// The line in device pixels from the cell's top-left corner, one light line thick.
    func pixelRect(x: TerminalBoxAxis, y: TerminalBoxAxis) -> TerminalBoxPixelRect {
        let along = isHorizontal ? x : y
        let across = isHorizontal ? y : x
        let lower = eighths.map {
            Int((CGFloat($0 * (across.length - across.light)) / CGFloat(TerminalBoxLayout.eighths)).rounded())
        } ?? across.band(thickness: across.light).lower
        let start = fromCentre ? along.band(thickness: along.light).lower : 0
        return isHorizontal
            ? TerminalBoxPixelRect(minX: start, minY: lower, maxX: along.length, maxY: lower + across.light)
            : TerminalBoxPixelRect(minX: lower, minY: start, maxX: lower + across.light, maxY: along.length)
    }
}
