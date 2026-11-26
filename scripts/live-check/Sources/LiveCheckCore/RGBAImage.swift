import Foundation

/// An 8-bit RGBA pixel buffer (row-major, `bytesPerRow` may include padding).
public struct RGBAImage: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let bytesPerRow: Int
    public let bytes: [UInt8]

    /// `nil` when the sizes do not fit the buffer.
    public init?(width: Int, height: Int, bytesPerRow: Int, bytes: [UInt8]) {
        guard width >= 0, height >= 0, bytesPerRow >= width * Limits.rgbaBytesPerPixel,
              bytes.count >= bytesPerRow * height
        else { return nil }
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
        self.bytes = bytes
    }

    public var pixelCount: Int {
        width * height
    }

    /// Byte offset of pixel (x, y).
    public func offset(x: Int, y: Int) -> Int {
        y * bytesPerRow + x * Limits.rgbaBytesPerPixel
    }
}
