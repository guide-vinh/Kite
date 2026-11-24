import CoreGraphics
import TerminalCore

/// Reads the Kite renderer's cursor cell in a canvas: five probe pixels on the edge pixel rows and columns and at the
/// centre, each tested with `isCursor`.
enum KiteCursorProbe {
    static func shape(
        in canvas: OffscreenCanvas,
        cell: CGRect,
        isCursor: (TerminalRGB) -> Bool
    ) -> DrawnCursorShape {
        let scale = canvas.scale
        let left = Int((cell.minX * scale).rounded()), right = Int((cell.maxX * scale).rounded()) - 1
        let top = Int((cell.minY * scale).rounded()), bottom = Int((cell.maxY * scale).rounded()) - 1
        let midX = (left + right) / 2, midY = (top + bottom) / 2
        func probe(_ x: Int, _ y: Int) -> Bool {
            isCursor(canvas.pixel(x: x, y: y))
        }
        return DrawnCursorShape(DrawnCursorShape.Probes(
            centre: probe(midX, midY),
            left: probe(left, midY),
            right: probe(right, midY),
            top: probe(midX, top),
            bottom: probe(midX, bottom)
        ))
    }
}
