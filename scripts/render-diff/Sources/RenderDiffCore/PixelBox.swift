/// A rectangle of pixels: `x`, `y` from the top left, `width` and `height` at least 1.
public struct PixelBox: Sendable, Hashable, CustomStringConvertible {
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Int {
        x + width
    }

    public var maxY: Int {
        y + height
    }

    public var area: Int {
        width * height
    }

    public var description: String {
        "(\(x),\(y),\(width),\(height))"
    }

    /// The area both boxes cover (0 when they do not overlap).
    public func intersectionArea(with other: PixelBox) -> Int {
        let overlapWidth = min(maxX, other.maxX) - max(x, other.x)
        let overlapHeight = min(maxY, other.maxY) - max(y, other.y)
        return overlapWidth > 0 && overlapHeight > 0 ? overlapWidth * overlapHeight : 0
    }

    /// Intersection over union, 0...1.
    public func overlapRatio(with other: PixelBox) -> Double {
        let shared = intersectionArea(with: other)
        let union = area + other.area - shared
        return union > 0 ? Double(shared) / Double(union) : 0
    }

    /// The larger of the empty spaces between the boxes along x and y (0 when they overlap or touch).
    public func gap(to other: PixelBox) -> Int {
        let horizontal = max(0, max(x, other.x) - min(maxX, other.maxX))
        let vertical = max(0, max(y, other.y) - min(maxY, other.maxY))
        return max(horizontal, vertical)
    }
}
