import CoreGraphics
import Testing

/// The memory of the Kite view driver's offscreen test canvas (brief KE-D item 1), measured, not estimated: a second
/// `OffscreenCanvas` of the same size and scale is made and filled (every page touched, as the driver's full-frame
/// draws touch its own), and the `phys_footprint` growth is read before it is released.
enum ParityCanvasCost {
    struct Cost {
        /// `phys_footprint` growth for the filled canvas.
        var footprintBytes: UInt64
        /// Width × height × 4 bytes of the bitmap.
        var pixelBytes: Int
    }

    private static let bytesPerPixel = 4

    static func measure(size: CGSize, scale: CGFloat) throws -> Cost {
        let before = try #require(TermPerfFootprint.bytes())
        let canvas = try OffscreenCanvas(size: size, scale: scale)
        canvas.context.setFillColor(CGColor(gray: 0.5, alpha: 1))
        canvas.context.fill(CGRect(origin: .zero, size: size))
        let after = try #require(TermPerfFootprint.bytes())
        return withExtendedLifetime(canvas) {
            Cost(
                footprintBytes: after > before ? after - before : 0,
                pixelBytes: canvas.pixelWidth * canvas.pixelHeight * bytesPerPixel
            )
        }
    }
}
