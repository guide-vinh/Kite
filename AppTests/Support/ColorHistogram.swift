import Foundation

/// Pixel colours counted in bins of `LayoutAuditLimits.contrastColorBinBits` bits per channel; each bin keeps the
/// average of the exact colours that fell in it. Pixels below `LayoutAuditLimits.contrastMinimumAlpha` are skipped
/// (nothing opaque was drawn there). Pixels are added row by row (`endRow()` after each): a bin that fills at least
/// `LayoutAuditLimits.contrastBandRowShare` of a row is a band there (a highlight, a selected row, a gradient's step),
/// and those pixels are counted in its `bandCount`.
struct ColorHistogram {
    struct Bin {
        var count = 0
        /// Pixels in rows the bin fills as a band.
        var bandCount = 0
        var red = 0.0
        var green = 0.0
        var blue = 0.0

        /// Most of the bin's pixels lie in rows it fills: a band, not ink.
        var isBand: Bool {
            Double(bandCount) >= Double(count) * LayoutAuditLimits.contrastBandPixelShare
        }

        var average: RGBA {
            let total = Double(max(count, 1))
            return RGBA(red: red / total, green: green / total, blue: blue / total)
        }
    }

    private(set) var bins: [Int: Bin] = [:]
    private(set) var total = 0
    /// The current row's pixels per bin, and its pixel count.
    private var row: [Int: Int] = [:]
    private var rowTotal = 0

    private static let channelMaximum = 255.0
    /// Bits of an 8-bit channel.
    private static let channelBits = 8

    /// Two bin keys whose channels differ by at most one bin each (the key itself included): one colour that the
    /// binning split, as a gradient or a dithered fill on a bin edge does (`#DAE8F6` and `#DAE8F8`).
    static func areNeighbours(_ first: Int, _ second: Int) -> Bool {
        let bits = LayoutAuditLimits.contrastColorBinBits
        let mask = (1 << bits) - 1
        return (0 ..< 3).allSatisfy { channel in
            let shift = channel * bits
            return abs(((first >> shift) & mask) - ((second >> shift) & mask)) <= 1
        }
    }

    /// The bin index of one channel (0...1).
    private func bin(_ channel: Double) -> Int {
        Int(channel * Self.channelMaximum) >> (Self.channelBits - LayoutAuditLimits.contrastColorBinBits)
    }

    /// Adds one premultiplied 8-bit pixel.
    mutating func add(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) {
        let opacity = Double(alpha) / Self.channelMaximum
        guard opacity >= LayoutAuditLimits.contrastMinimumAlpha else {
            return
        }
        let r = min(1, Double(red) / Self.channelMaximum / opacity)
        let g = min(1, Double(green) / Self.channelMaximum / opacity)
        let b = min(1, Double(blue) / Self.channelMaximum / opacity)
        let bits = LayoutAuditLimits.contrastColorBinBits
        let key = (bin(r) << (2 * bits)) | (bin(g) << bits) | bin(b)
        bins[key, default: Bin()].count += 1
        bins[key, default: Bin()].red += r
        bins[key, default: Bin()].green += g
        bins[key, default: Bin()].blue += b
        total += 1
        row[key, default: 0] += 1
        rowTotal += 1
    }

    /// Ends a row of pixels: the bins that fill at least `contrastBandRowShare` of it count those pixels as band.
    mutating func endRow() {
        let minimum = Double(rowTotal) * LayoutAuditLimits.contrastBandRowShare
        for (key, count) in row where Double(count) >= minimum {
            bins[key, default: Bin()].bandCount += count
        }
        row.removeAll(keepingCapacity: true)
        rowTotal = 0
    }
}
