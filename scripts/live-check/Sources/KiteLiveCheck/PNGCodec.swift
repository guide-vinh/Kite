import CoreGraphics
import Foundation
import ImageIO
import LiveCheckCore

/// PNG encoding and decoding of `RGBAImage` with CoreGraphics and ImageIO (no `sips`).
enum PNGCodec {
    /// Uniform type identifier of PNG (ImageIO takes the string).
    private static let pngType = "public.png"

    static func write(_ image: RGBAImage, to url: URL) throws {
        let colourSpace = CGColorSpaceCreateDeviceRGB()
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: Data(image.bytes) as CFData),
              let cgImage = CGImage(
                  width: image.width, height: image.height, bitsPerComponent: 8,
                  bitsPerPixel: 8 * Limits.rgbaBytesPerPixel, bytesPerRow: image.bytesPerRow, space: colourSpace,
                  bitmapInfo: info, provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              )
        else { throw HarnessError.imageFailed("cannot create the image") }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, pngType as CFString, 1, nil)
        else { throw HarnessError.imageFailed("cannot write \(url.path)") }
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination)
        else { throw HarnessError.imageFailed("cannot write \(url.path)") }
    }

    /// Decodes a PNG (or any ImageIO format) into 8-bit RGBA.
    static func read(_ url: URL) throws -> RGBAImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw HarnessError.imageFailed("cannot read \(url.path)") }
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = width * Limits.rgbaBytesPerPixel
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn, let image = RGBAImage(width: width, height: height, bytesPerRow: bytesPerRow, bytes: bytes)
        else { throw HarnessError.imageFailed("cannot read \(url.path)") }
        return image
    }
}
