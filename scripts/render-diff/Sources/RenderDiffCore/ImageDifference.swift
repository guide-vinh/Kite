/// One image that differs between the two folders, with the box around its changed pixels.
public struct ImageDifference: Sendable, Equatable {
    public let name: String
    public let size: PixelSize
    public let box: PixelBox
    public let changedPixels: Int
    public let family: String

    public init(name: String, size: PixelSize, box: PixelBox, changedPixels: Int) {
        self.name = name
        self.size = size
        self.box = box
        self.changedPixels = changedPixels
        family = ScreenFamily.family(of: name)
    }
}
