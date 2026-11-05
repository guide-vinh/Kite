import CoreGraphics
import Foundation
import ImageIO
import TerminalCore
import Testing
import UniformTypeIdentifiers

/// An sRGB RGBA bitmap whose user space is flipped and in points (like `TerminalGridView`), for pixel probes.
final class OffscreenCanvas {
    let context: CGContext
    let scale: CGFloat
    let pixelWidth: Int
    let pixelHeight: Int
    private static let bytesPerPixel = 4

    init(size: CGSize, scale: CGFloat) throws {
        self.scale = scale
        pixelWidth = Int((size.width * scale).rounded(.up))
        pixelHeight = Int((size.height * scale).rounded(.up))
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        context = try #require(CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * Self.bytesPerPixel,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.translateBy(x: 0, y: CGFloat(pixelHeight))
        context.scaleBy(x: scale, y: -scale)
    }

    /// The colour of device pixel (`x`, `y`), `y` counted from the top.
    func pixel(x: Int, y: Int) -> TerminalRGB {
        guard let data = context.data, x >= 0, y >= 0, x < pixelWidth, y < pixelHeight else {
            return TerminalRGB(red: 0, green: 0, blue: 0)
        }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        // The bitmap's first row in memory is the top row of the image.
        let offset = y * context.bytesPerRow + x * Self.bytesPerPixel
        return TerminalRGB(red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2])
    }

    /// The device pixel at the point (`x`, `y`) in flipped user space.
    func pixel(atPoint point: CGPoint) -> TerminalRGB {
        pixel(x: Int((point.x * scale).rounded(.down)), y: Int((point.y * scale).rounded(.down)))
    }

    /// Device pixels of `rect` (points) that differ from `background`.
    func inkPixels(in rect: CGRect, background: TerminalRGB) -> [(x: Int, y: Int)] {
        var ink: [(x: Int, y: Int)] = []
        let minX = Int((rect.minX * scale).rounded()), maxX = Int((rect.maxX * scale).rounded())
        let minY = Int((rect.minY * scale).rounded()), maxY = Int((rect.maxY * scale).rounded())
        for y in minY ..< maxY {
            for x in minX ..< maxX where pixel(x: x, y: y) != background {
                ink.append((x, y))
            }
        }
        return ink
    }

    /// Whether every pixel of `rect` (points) equals `color`.
    func isFilled(_ rect: CGRect, with color: TerminalRGB) -> Bool {
        inkPixels(in: rect, background: color).isEmpty
    }

    /// How many device pixels differ from `other` (a canvas of the same size); every pixel when the sizes differ.
    func differingPixelCount(from other: OffscreenCanvas) -> Int {
        guard pixelWidth == other.pixelWidth, pixelHeight == other.pixelHeight else {
            return max(pixelWidth * pixelHeight, other.pixelWidth * other.pixelHeight)
        }
        var count = 0
        for y in 0 ..< pixelHeight {
            for x in 0 ..< pixelWidth where pixel(x: x, y: y) != other.pixel(x: x, y: y) {
                count += 1
            }
        }
        return count
    }

    /// The distinct colours of every device pixel.
    func colors() -> Set<TerminalRGB> {
        var colors = Set<TerminalRGB>()
        for y in 0 ..< pixelHeight {
            for x in 0 ..< pixelWidth {
                colors.insert(pixel(x: x, y: y))
            }
        }
        return colors
    }

    /// The bitmap as PNG data.
    func pngData() throws -> Data {
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
