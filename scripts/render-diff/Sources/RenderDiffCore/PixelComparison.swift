/// How two same-sized images differ: the number of changed pixels and the box around them (nil when identical).
public struct PixelComparison: Sendable, Equatable {
    public let changedPixels: Int
    public let box: PixelBox?

    public init(changedPixels: Int, box: PixelBox?) {
        self.changedPixels = changedPixels
        self.box = box
    }

    public var isIdentical: Bool {
        changedPixels == 0
    }
}
