import Foundation

/// The `stripes.png` fixture: 640 × 400, horizontal stripes 50 px high in two colours (the user's script's colours),
/// as an RGBA buffer the executable encodes as PNG.
public struct StripePattern: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let stripeHeight: Int
    public let first: StripeColour
    public let second: StripeColour

    public init() {
        width = 640
        height = 400
        stripeHeight = 50
        first = StripeColour(red: 0x30, green: 0x80, blue: 0xC0)
        second = StripeColour(red: 0xE0, green: 0xA0, blue: 0x30)
    }

    public func colour(row: Int) -> StripeColour {
        (row / stripeHeight).isMultiple(of: 2) ? first : second
    }

    public func image() -> RGBAImage? {
        let bytesPerRow = width * Limits.rgbaBytesPerPixel
        var bytes = [UInt8](repeating: UInt8.max, count: bytesPerRow * height)
        for row in 0 ..< height {
            let colour = colour(row: row)
            for column in 0 ..< width {
                let index = row * bytesPerRow + column * Limits.rgbaBytesPerPixel
                bytes[index] = colour.red
                bytes[index + 1] = colour.green
                bytes[index + 2] = colour.blue
            }
        }
        return RGBAImage(width: width, height: height, bytesPerRow: bytesPerRow, bytes: bytes)
    }
}
