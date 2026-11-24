import AppKit

/// Ink measurements on a snapshot of a terminal view (step 50 X1b, A5): which device pixels differ from the
/// background, read from the bitmap's own bytes (rows from the top of the view).
struct AgentInk {
    /// Channel difference below which a pixel counts as background (anti-aliasing noise of a blank cell is 0).
    static let threshold = 8
    private static let bitsPerSample = 8
    /// `inkCount` looks at every `countStride`-th pixel in each direction (a coverage estimate, 1/16 of the work).
    static let countStride = 4

    private let rep: NSBitmapImageRep
    private let background: [Int]

    /// `background` is read at the bitmap's bottom-right pixel, which the fixtures leave blank.
    init(_ rep: NSBitmapImageRep) {
        self.rep = rep
        background = Self.pixel(rep, x: rep.pixelsWide - 1, y: rep.pixelsHigh - 1)
    }

    var pixelsWide: Int {
        rep.pixelsWide
    }

    var pixelsHigh: Int {
        rep.pixelsHigh
    }

    private static func pixel(_ rep: NSBitmapImageRep, x: Int, y: Int) -> [Int] {
        var values = [Int](repeating: 0, count: rep.samplesPerPixel)
        values.withUnsafeMutableBufferPointer { buffer in
            if let base = buffer.baseAddress {
                rep.getPixel(base, atX: x, y: y)
            }
        }
        return values
    }

    /// Reads the bitmap's bytes directly when they are 8 bits per sample, unplanar (every snapshot here); else
    /// `getPixel`.
    func isInk(x: Int, y: Int) -> Bool {
        if rep.bitsPerSample == Self.bitsPerSample, !rep.isPlanar, let data = rep.bitmapData {
            let offset = y * rep.bytesPerRow + x * rep.samplesPerPixel
            for sample in 0 ..< min(rep.samplesPerPixel, background.count)
                where abs(Int(data[offset + sample]) - background[sample]) > Self.threshold
            {
                return true
            }
            return false
        }
        let value = Self.pixel(rep, x: x, y: y)
        return zip(value, background).contains { abs($0 - $1) > Self.threshold }
    }

    /// The bounding box of the ink inside `rect` (device pixels, clamped to the bitmap), nil when there is none.
    func inkBox(in rect: CGRect) -> CGRect? {
        let xs = max(0, Int(rect.minX.rounded(.down))) ..< min(pixelsWide, Int(rect.maxX.rounded(.up)))
        let ys = max(0, Int(rect.minY.rounded(.down))) ..< min(pixelsHigh, Int(rect.maxY.rounded(.up)))
        var minX = Int.max, minY = Int.max, maxX = Int.min, maxY = Int.min
        for y in ys {
            for x in xs where isInk(x: x, y: y) {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard minX <= maxX else {
            return nil
        }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// About how many pixels in `rect` differ from the background: every `countStride`-th pixel in each direction
    /// is looked at and counts for `countStride²`.
    func inkCount(in rect: CGRect) -> Int {
        let xs = stride(from: max(0, Int(rect.minX)), to: min(pixelsWide, Int(rect.maxX)), by: Self.countStride)
        let ys = stride(from: max(0, Int(rect.minY)), to: min(pixelsHigh, Int(rect.maxY)), by: Self.countStride)
        let sampled = ys.reduce(0) { total, y in total + xs.count(where: { isInk(x: $0, y: y) }) }
        return sampled * Self.countStride * Self.countStride
    }
}
