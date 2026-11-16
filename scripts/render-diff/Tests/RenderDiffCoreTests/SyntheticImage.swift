import RenderDiffCore

/// A test image: a flat colour with painted rectangles.
struct SyntheticImage {
    static let background: [UInt8] = [240, 240, 240, 255]

    let width: Int
    let height: Int
    private(set) var bytes: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        bytes = Array((0 ..< width * height).map { _ in Self.background }.joined())
    }

    func painting(_ box: PixelBox, rgba: [UInt8]) -> SyntheticImage {
        var copy = self
        for row in box.y ..< box.maxY {
            for column in box.x ..< box.maxX {
                let offset = (row * width + column) * PixelBuffer.bytesPerPixel
                copy.bytes.replaceSubrange(offset ..< offset + PixelBuffer.bytesPerPixel, with: rgba)
            }
        }
        return copy
    }

    var buffer: PixelBuffer? {
        PixelBuffer(width: width, height: height, bytes: bytes)
    }
}
