import CoreGraphics

/// An image file decoded for display: its first frame, upright (EXIF orientation applied), and its sizes.
public struct DecodedImage: Sendable, Equatable {
    public let image: CGImage
    /// The decoded frame's size in pixels.
    public let pixelWidth: Int
    public let pixelHeight: Int
    /// The file's size on disk, in bytes.
    public let fileSize: Int64

    public init(image: CGImage, fileSize: Int64) {
        self.image = image
        pixelWidth = image.width
        pixelHeight = image.height
        self.fileSize = fileSize
    }
}
