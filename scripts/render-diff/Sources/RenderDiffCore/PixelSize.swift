/// An image size in pixels.
public struct PixelSize: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var description: String {
        "\(width)×\(height)"
    }

    public static func < (lhs: PixelSize, rhs: PixelSize) -> Bool {
        (lhs.width, lhs.height) < (rhs.width, rhs.height)
    }
}
