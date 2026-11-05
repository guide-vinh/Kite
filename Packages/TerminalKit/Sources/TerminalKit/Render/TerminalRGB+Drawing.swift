import CoreGraphics
import TerminalCore

extension TerminalRGB {
    /// The largest 8-bit channel value.
    static let channelMax: Double = 255

    /// This colour as an opaque sRGB `CGColor`.
    var cgColor: CGColor {
        cgColor(alpha: 1)
    }

    /// This colour in sRGB at `alpha` (0…1).
    func cgColor(alpha: Double) -> CGColor {
        CGColor(
            srgbRed: CGFloat(Double(red) / Self.channelMax),
            green: CGFloat(Double(green) / Self.channelMax),
            blue: CGFloat(Double(blue) / Self.channelMax),
            alpha: CGFloat(alpha)
        )
    }

    /// This colour moved `fraction` (0…1) of the way toward `other`, per channel, rounded.
    func blended(toward other: TerminalRGB, fraction: CGFloat) -> TerminalRGB {
        func mix(_ from: UInt8, _ to: UInt8) -> UInt8 {
            UInt8((CGFloat(from) + (CGFloat(to) - CGFloat(from)) * fraction).rounded())
        }
        return TerminalRGB(red: mix(red, other.red), green: mix(green, other.green), blue: mix(blue, other.blue))
    }
}
