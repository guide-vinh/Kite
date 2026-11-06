import AppKit

/// Compares two PNG files on decoded pixels: both are drawn into 8-bit RGBA sRGB buffers of the same size, so a
/// difference in PNG encoding (chunks, compression, colour profile bytes) is not counted, only what the pixels show.
/// Evidence helper for brief 28 round C (`PixelIdentityTests`); no external tools.
@MainActor
enum PixelDiff {
    /// The result of one comparison.
    struct Result {
        /// Pixel size of the first image.
        let width: Int
        let height: Int
        /// The two images have different pixel sizes (nothing else is compared).
        let sizeMismatch: Bool
        /// Pixels where any channel differs at all.
        let differing: Int
        /// Pixels where some channel differs by more than `noiseLevel` (8-bit steps).
        let differingAboveNoise: Int
        /// The largest channel difference seen, in 8-bit steps.
        let maxDelta: Int
        /// The smallest rectangle (pixels, top-left origin) holding every differing pixel; `nil` when none differ.
        let bounds: CGRect?
        /// The differing pixels in red over a faded copy of the first image; `nil` when none differ.
        let mask: NSBitmapImageRep?
    }

    /// A channel difference at or below this many 8-bit steps counts as colour-conversion noise.
    static let noiseLevel = 2
    private static let channels = 4
    /// The faded first image under the mask, as a fraction of its brightness.
    private static let maskFade = 0.3

    /// Decodes `url` into RGBA8 sRGB bytes, row 0 at the top.
    static func decode(_ url: URL) -> (width: Int, height: Int, bytes: [UInt8])? {
        guard let data = try? Data(contentsOf: url), // A missing file is reported as `nil` by the caller.
              let image = NSBitmapImageRep(data: data)?.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else {
            return nil
        }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * channels)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * channels, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? (image.width, image.height, bytes) : nil
    }

    /// Compares the PNGs at `first` and `second`; `nil` when either cannot be read.
    static func compare(_ first: URL, _ second: URL) -> Result? {
        guard let lhs = decode(first), let rhs = decode(second) else {
            return nil
        }
        guard lhs.width == rhs.width, lhs.height == rhs.height else {
            return Result(
                width: lhs.width, height: lhs.height, sizeMismatch: true, differing: 0, differingAboveNoise: 0,
                maxDelta: 0, bounds: nil, mask: nil
            )
        }
        var differing = 0, aboveNoise = 0, maxDelta = 0
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        var flags = [Bool](repeating: false, count: lhs.width * lhs.height)
        for pixel in 0 ..< lhs.width * lhs.height {
            let offset = pixel * channels
            var delta = 0
            for channel in 0 ..< channels {
                delta = max(delta, abs(Int(lhs.bytes[offset + channel]) - Int(rhs.bytes[offset + channel])))
            }
            guard delta > 0 else {
                continue
            }
            flags[pixel] = true
            differing += 1
            aboveNoise += delta > noiseLevel ? 1 : 0
            maxDelta = max(maxDelta, delta)
            let x = pixel % lhs.width, y = pixel / lhs.width
            minX = min(minX, x); minY = min(minY, y); maxX = max(maxX, x); maxY = max(maxY, y)
        }
        let bounds = differing == 0 ? nil : CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        return Result(
            width: lhs.width, height: lhs.height, sizeMismatch: false, differing: differing,
            differingAboveNoise: aboveNoise, maxDelta: maxDelta, bounds: bounds,
            mask: differing == 0 ? nil : mask(lhs.bytes, flags: flags, width: lhs.width, height: lhs.height)
        )
    }

    /// The first image faded, with every flagged pixel in opaque red.
    private static func mask(_ bytes: [UInt8], flags: [Bool], width: Int, height: Int) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
            samplesPerPixel: channels, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: width * channels, bitsPerPixel: 0
        ), let data = rep.bitmapData else {
            return nil
        }
        for pixel in 0 ..< width * height {
            let offset = pixel * channels
            let red: UInt8 = 255
            data[offset] = flags[pixel] ? red : UInt8(Double(bytes[offset]) * maskFade)
            data[offset + 1] = flags[pixel] ? 0 : UInt8(Double(bytes[offset + 1]) * maskFade)
            data[offset + 2] = flags[pixel] ? 0 : UInt8(Double(bytes[offset + 2]) * maskFade)
            data[offset + 3] = UInt8.max
        }
        return rep
    }
}
