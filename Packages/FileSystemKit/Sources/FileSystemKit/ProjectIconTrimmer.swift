import CoreGraphics

/// Trims an icon's transparent margins and scales it down to fit a size. Pure: works on the image it is given.
enum ProjectIconTrimmer {
    /// `image` cropped to the bounding box of its pixels at least `alphaThreshold` opaque, then scaled down (never up)
    /// so its longest side is at most `maxSide`; `nil` when no pixel is that opaque.
    static func trimmed(_ image: CGImage, alphaThreshold: UInt8, maxSide: Int) -> CGImage? {
        guard let context = rgbaContext(width: image.width, height: image.height) else {
            return nil
        }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.draw(image, in: bounds)
        guard let box = opaqueBox(of: context, alphaThreshold: alphaThreshold),
              let full = context.makeImage(), let cropped = full.cropping(to: box)
        else {
            return nil
        }
        return scaledDown(cropped, maxSide: maxSide)
    }

    /// The smallest rectangle (top-left origin, the image's own pixel space) holding every pixel at least
    /// `alphaThreshold` opaque.
    static func opaqueBox(of context: CGContext, alphaThreshold: UInt8) -> CGRect? {
        guard let data = context.data else {
            return nil
        }
        let pixels = data.bindMemory(to: UInt8.self, capacity: context.bytesPerRow * context.height)
        var minX = context.width, minY = context.height, maxX = -1, maxY = -1
        for row in 0 ..< context.height {
            let start = row * context.bytesPerRow
            for column in 0 ..< context.width {
                guard pixels[start + column * bytesPerPixel + alphaOffset] >= alphaThreshold else {
                    continue
                }
                minX = min(minX, column)
                maxX = max(maxX, column)
                minY = min(minY, row)
                maxY = max(maxY, row)
            }
        }
        guard maxX >= minX, maxY >= minY else {
            return nil
        }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// `image` scaled so its longest side is at most `maxSide` (unchanged when it already fits).
    static func scaledDown(_ image: CGImage, maxSide: Int) -> CGImage? {
        let longest = max(image.width, image.height)
        guard longest > maxSide, maxSide > 0 else {
            return image
        }
        let factor = Double(maxSide) / Double(longest)
        let width = max(1, Int((Double(image.width) * factor).rounded()))
        let height = max(1, Int((Double(image.height) * factor).rounded()))
        guard let context = rgbaContext(width: width, height: height) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    /// An 8-bit RGBA context (premultiplied alpha last) in sRGB.
    static func rgbaContext(width: Int, height: Int) -> CGContext? {
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGContext(
            data: nil, width: width, height: height, bitsPerComponent: bitsPerComponent,
            bytesPerRow: width * bytesPerPixel, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    private static let bitsPerComponent = 8
    private static let bytesPerPixel = 4
    /// Alpha is the last byte of each RGBA pixel.
    private static let alphaOffset = 3
}
