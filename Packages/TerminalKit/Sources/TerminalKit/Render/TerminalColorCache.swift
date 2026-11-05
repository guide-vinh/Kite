import CoreGraphics
import TerminalCore

/// The `CGColor`s the renderer fills and strokes with, one per (colour, alpha) (brief T17 round B2). Creating a
/// `CGColor` per fill cost about a quarter of a full redraw (each creation evaluates the sRGB colour space's
/// profile); a frame uses few distinct colours, so they are made once. Emptied when it reaches
/// `TerminalKitLimits.maxCachedColors` (truecolor output can name many colours).
final class TerminalColorCache {
    private var colors: [UInt64: CGColor] = [:]
    /// Bits of the key that hold the alpha (a `Float` bit pattern), below the 24 bits of the colour.
    private static let alphaKeyBits: UInt64 = 32
    private static let redShift: UInt64 = 16
    private static let greenShift: UInt64 = 8

    /// How many colours are cached (read by tests).
    var count: Int {
        colors.count
    }

    /// `rgb` in sRGB at `alpha` (0…1), the same colour as `TerminalRGB.cgColor(alpha:)`.
    func color(_ rgb: TerminalRGB, alpha: Double = 1) -> CGColor {
        let channels = UInt64(rgb.red) << Self.redShift | UInt64(rgb.green) << Self.greenShift | UInt64(rgb.blue)
        let key = channels << Self.alphaKeyBits | UInt64(Float(alpha).bitPattern)
        if let cached = colors[key] {
            return cached
        }
        if colors.count >= TerminalKitLimits.maxCachedColors {
            colors.removeAll(keepingCapacity: true)
        }
        let color = rgb.cgColor(alpha: alpha)
        colors[key] = color
        return color
    }
}
