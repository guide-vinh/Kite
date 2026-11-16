import Foundation

/// Pixel colours counted in bins of `LayoutAuditLimits.contrastColorBinBits` bits per channel; each bin keeps the
/// average of the exact colours that fell in it. Pixels below `LayoutAuditLimits.contrastMinimumAlpha` are skipped
/// (nothing opaque was drawn there).
struct ColorHistogram {
    struct Bin {
        var count = 0
        var red = 0.0
        var green = 0.0
        var blue = 0.0

        var average: RGBA {
            let total = Double(max(count, 1))
            return RGBA(red: red / total, green: green / total, blue: blue / total)
        }
    }

    private(set) var bins: [Int: Bin] = [:]
    private(set) var total = 0

    private static let channelMaximum = 255.0
    /// Bits of an 8-bit channel.
    private static let channelBits = 8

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
    }
}
