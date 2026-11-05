import Foundation

/// An 8-bit-per-channel RGB colour, what `TerminalPalette` resolves a `TerminalColor` to.
public struct TerminalRGB: Sendable, Hashable {
    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}
