/// An sRGB color for the terminal theme, as components in `0...1` (UI-framework free, so CoreKit stays UI-free).
public struct TerminalColor: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    /// Components are clamped to `0...1`.
    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
        self.alpha = Self.clamp(alpha)
    }

    /// A color from a 24-bit `0xRRGGBB` value, e.g. `TerminalColor(rgb: 0x1D1D1F)`.
    public init(rgb: UInt32, alpha: Double = 1) {
        self.init(
            red: Self.channel(rgb, shift: Self.redShift),
            green: Self.channel(rgb, shift: Self.greenShift),
            blue: Self.channel(rgb, shift: 0),
            alpha: alpha
        )
    }

    private static let redShift: UInt32 = 16
    private static let greenShift: UInt32 = 8
    private static let channelMask: UInt32 = 0xFF
    private static let channelMax: Double = 255

    private static func channel(_ rgb: UInt32, shift: UInt32) -> Double {
        Double((rgb >> shift) & channelMask) / channelMax
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
