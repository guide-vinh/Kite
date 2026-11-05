import CoreGraphics
import Testing

/// A 32-bit RGBA bitmap in a given colour space whose user space is flipped and in points (like `TerminalGridView`),
/// for comparing a layer's pixels with a direct drawing in the colour space the layer was drawn in (round B5).
final class ColorSpaceCanvas {
    let context: CGContext
    let pixelWidth: Int
    let pixelHeight: Int
    private static let bytesPerPixel = 4
    private static let bitsPerComponent = 8

    init(size: CGSize, scale: CGFloat, space: CGColorSpace) throws {
        pixelWidth = Int((size.width * scale).rounded(.up))
        pixelHeight = Int((size.height * scale).rounded(.up))
        context = try #require(CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: Self.bitsPerComponent,
            bytesPerRow: pixelWidth * Self.bytesPerPixel,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.translateBy(x: 0, y: CGFloat(pixelHeight))
        context.scaleBy(x: scale, y: -scale)
    }

    /// How many device pixels differ from `other` (compared as whole 32-bit pixels); every pixel when the sizes
    /// differ.
    func differingPixelCount(from other: ColorSpaceCanvas) -> Int {
        guard pixelWidth == other.pixelWidth, pixelHeight == other.pixelHeight,
              let mine = context.data, let theirs = other.context.data
        else {
            return max(pixelWidth * pixelHeight, other.pixelWidth * other.pixelHeight)
        }
        var count = 0
        for y in 0 ..< pixelHeight {
            let row = mine.advanced(by: y * context.bytesPerRow).assumingMemoryBound(to: UInt32.self)
            let otherRow = theirs.advanced(by: y * other.context.bytesPerRow).assumingMemoryBound(to: UInt32.self)
            for x in 0 ..< pixelWidth where row[x] != otherRow[x] {
                count += 1
            }
        }
        return count
    }
}
