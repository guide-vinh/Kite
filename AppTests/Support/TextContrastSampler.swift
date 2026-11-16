import AppKit

/// Reads the background and text colours of rects of a captured bitmap. The bitmap is redrawn once into an 8-bit sRGB
/// buffer (so any colour space and backing scale reads alike); each rect is then a histogram of its pixels: the most
/// common colour is the background, the colour with the largest contrast to it that covers at least
/// `LayoutAuditLimits.contrastMinimumTextShare` of the pixels is the text.
struct TextContrastSampler: Sendable {
    /// Bitmap pixels per point.
    let scale: Double
    let pixelsWide: Int
    let pixelsHigh: Int
    /// The bitmap's top-left corner in the coordinates of the rects asked for (points).
    let origin: CGPoint
    /// Premultiplied sRGB RGBA, 4 bytes per pixel, rows top first.
    private let bytes: [UInt8]

    private static let bytesPerPixel = 4

    /// - Parameters:
    ///   - bitmap: the capture.
    ///   - pointWidth: the width in points the bitmap covers (its backing scale is `pixelsWide / pointWidth`).
    ///   - origin: the bitmap's top-left corner in the coordinates rects are given in.
    init?(bitmap: NSBitmapImageRep, pointWidth: CGFloat, origin: CGPoint = .zero) {
        guard pointWidth > 0, let image = bitmap.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else {
            return nil
        }
        let width = image.width
        let height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * Self.bytesPerPixel)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * Self.bytesPerPixel, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else {
            return nil
        }
        scale = Double(width) / Double(pointWidth)
        pixelsWide = width
        pixelsHigh = height
        self.origin = origin
        bytes = buffer
    }

    /// The colours inside `rect` (points), or `nil` when it covers no opaque pixel or holds a single colour.
    func sample(_ rect: CGRect) -> TextContrastSample? {
        let histogram = histogram(in: rect)
        guard histogram.total > 0,
              let background = histogram.bins.values.max(by: { $0.count < $1.count })?.average
        else {
            return nil
        }
        let minimum = Double(histogram.total) * LayoutAuditLimits.contrastMinimumTextShare
        let text = histogram.bins.values
            .filter { Double($0.count) >= minimum }
            .map { (color: $0.average, share: Double($0.count) / Double(histogram.total)) }
            .max { WCAGContrast.ratio($0.color, background) < WCAGContrast.ratio($1.color, background) }
        guard let text, text.color != background else {
            return nil
        }
        return TextContrastSample(background: background, text: text.color, textShare: text.share)
    }

    private func histogram(in rect: CGRect) -> ColorHistogram {
        let minX = max(0, Int(((rect.minX - origin.x) * scale).rounded(.down)))
        let maxX = min(pixelsWide, Int(((rect.maxX - origin.x) * scale).rounded(.up)))
        let minY = max(0, Int(((rect.minY - origin.y) * scale).rounded(.down)))
        let maxY = min(pixelsHigh, Int(((rect.maxY - origin.y) * scale).rounded(.up)))
        var histogram = ColorHistogram()
        guard minX < maxX, minY < maxY else {
            return histogram
        }
        for y in minY ..< maxY {
            for x in minX ..< maxX {
                let offset = (y * pixelsWide + x) * Self.bytesPerPixel
                histogram.add(
                    red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2], alpha: bytes[offset + 3]
                )
            }
        }
        return histogram
    }
}
