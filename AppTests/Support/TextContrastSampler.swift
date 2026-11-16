import AppKit

/// Reads the background and text colours of rects of a captured bitmap. The bitmap is redrawn once into an 8-bit sRGB
/// buffer (so any colour space and backing scale reads alike); each rect is then a histogram of its pixels: the most
/// common colour is the background, the colour with the largest contrast to it that covers at least
/// `LayoutAuditLimits.contrastMinimumTextShare` of the pixels and is not a band (`ColorHistogram`) is the text.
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
    private static let channelMaximum = 255.0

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

    /// The colours inside `rect` (points), or `nil` when it covers no opaque pixel or holds a single colour. A bin
    /// next to the background's (`ColorHistogram.areNeighbours`) is the background split by the binning (a gradient or
    /// a dithered fill on a bin edge), never the text.
    func sample(_ rect: CGRect) -> TextContrastSample? {
        let histogram = histogram(in: rect)
        guard histogram.total > 0, let (backgroundKey, backgroundBin) = histogram.bins.max(by: {
            $0.value.count < $1.value.count
        }) else {
            return nil
        }
        let background = backgroundBin.average
        let minimum = Double(histogram.total) * LayoutAuditLimits.contrastMinimumTextShare
        let text = histogram.bins
            .filter { key, bin in
                Double(bin.count) >= minimum && !bin.isBand && !ColorHistogram.areNeighbours(key, backgroundKey)
            }
            .values
            .map { (color: $0.average, share: Double($0.count) / Double(histogram.total)) }
            .max { WCAGContrast.ratio($0.color, background) < WCAGContrast.ratio($1.color, background) }
        guard let text, text.color != background else {
            return nil
        }
        return TextContrastSample(background: background, text: text.color, textShare: text.share)
    }

    /// The share of `rect`'s pixels that `own` (a capture of the view that draws the text, alone) draws at least half
    /// opaque and that this bitmap does not show as `own` drawn over anything: something drawn above the view changed
    /// them (`CoveredTextProbe`). A pixel `own` draws with opacity `a` and colour `o` (premultiplied) shows in the
    /// window as `o + (1 - a) × below`, so each channel may lie between `o` and `o + 1 - a`, within
    /// `LayoutAuditLimits.coveredColorTolerance`. `nil` when `own` draws nothing opaque in `rect`.
    func changedShare(of own: TextContrastSampler, in rect: CGRect) -> Double? {
        let tolerance = LayoutAuditLimits.coveredColorTolerance
        var drawn = 0
        var changed = 0
        forEachPixel(in: rect) { offset, point in
            guard let ownPixel = own.pixel(at: point), ownPixel[3] >= LayoutAuditLimits.contrastMinimumAlpha else {
                return
            }
            drawn += 1
            let free = 1 - ownPixel[3]
            let isChanged = (0 ..< 3).contains { channel in
                let difference = Double(bytes[offset + channel]) / Self.channelMaximum - ownPixel[channel]
                return difference < -tolerance || difference > free + tolerance
            }
            changed += isChanged ? 1 : 0
        }
        return drawn > 0 ? Double(changed) / Double(drawn) : nil
    }

    /// The premultiplied colour and opacity (0...1 each) of the pixel under `point`, `nil` outside the bitmap.
    private func pixel(at point: CGPoint) -> [Double]? {
        let x = Int(((point.x - origin.x) * scale).rounded(.down))
        let y = Int(((point.y - origin.y) * scale).rounded(.down))
        guard x >= 0, x < pixelsWide, y >= 0, y < pixelsHigh else {
            return nil
        }
        let offset = (y * pixelsWide + x) * Self.bytesPerPixel
        return (0 ..< Self.bytesPerPixel).map { Double(bytes[offset + $0]) / Self.channelMaximum }
    }

    private func histogram(in rect: CGRect) -> ColorHistogram {
        var histogram = ColorHistogram()
        var lastRow: Int?
        forEachPixel(in: rect) { offset, _ in
            let row = offset / (pixelsWide * Self.bytesPerPixel)
            if let lastRow, lastRow != row {
                histogram.endRow()
            }
            lastRow = row
            histogram.add(
                red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2], alpha: bytes[offset + 3]
            )
        }
        histogram.endRow()
        return histogram
    }

    /// Calls `body` with the byte offset and the centre (points) of every pixel of the bitmap inside `rect`.
    private func forEachPixel(in rect: CGRect, _ body: (Int, CGPoint) -> Void) {
        let minX = max(0, Int(((rect.minX - origin.x) * scale).rounded(.down)))
        let maxX = min(pixelsWide, Int(((rect.maxX - origin.x) * scale).rounded(.up)))
        let minY = max(0, Int(((rect.minY - origin.y) * scale).rounded(.down)))
        let maxY = min(pixelsHigh, Int(((rect.maxY - origin.y) * scale).rounded(.up)))
        guard minX < maxX, minY < maxY else {
            return
        }
        for y in minY ..< maxY {
            for x in minX ..< maxX {
                let point = CGPoint(x: origin.x + (Double(x) + 0.5) / scale, y: origin.y + (Double(y) + 0.5) / scale)
                body((y * pixelsWide + x) * Self.bytesPerPixel, point)
            }
        }
    }
}
