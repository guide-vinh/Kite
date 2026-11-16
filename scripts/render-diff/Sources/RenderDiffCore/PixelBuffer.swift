/// An image as 8-bit RGBA, rows top to bottom, `width * 4` bytes per row.
public struct PixelBuffer: Sendable, Equatable {
    public static let bytesPerPixel = 4

    public let width: Int
    public let height: Int
    public let bytes: [UInt8]

    /// Nil when `bytes` does not hold exactly `width * height` pixels.
    public init?(width: Int, height: Int, bytes: [UInt8]) {
        guard width > 0, height > 0, bytes.count == width * height * Self.bytesPerPixel else { return nil }
        self.width = width
        self.height = height
        self.bytes = bytes
    }

    public var size: PixelSize {
        PixelSize(width: width, height: height)
    }
}
