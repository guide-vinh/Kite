import Foundation

public extension RGBAImage {
    /// The pixels of the box at (`x`, `y`) of `width` × `height`; `nil` when the box is empty or leaves the image.
    func cropped(x: Int, y: Int, width: Int, height: Int) -> RGBAImage? {
        guard x >= 0, y >= 0, width > 0, height > 0, x + width <= self.width, y + height <= self.height else {
            return nil
        }
        let rowBytes = width * Limits.rgbaBytesPerPixel
        var bytes: [UInt8] = []
        bytes.reserveCapacity(rowBytes * height)
        for row in y ..< y + height {
            let start = offset(x: x, y: row)
            bytes.append(contentsOf: self.bytes[start ..< start + rowBytes])
        }
        return RGBAImage(width: width, height: height, bytesPerRow: rowBytes, bytes: bytes)
    }
}
