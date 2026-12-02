/// An image in a transcript (pasted by the user, or in a tool result), without its pixels: where it is, its type and
/// size, and its pixel size read from the image header so a view can reserve its space before decoding it.
public struct ChatImageRef: Sendable, Equatable, Hashable {
    public let location: ChatContentRef
    /// e.g. `image/png`.
    public let mediaType: String
    /// The decoded image's size in bytes.
    public let byteCount: Int
    /// From the PNG IHDR or JPEG SOF header; nil when the header was not found.
    public let pixelWidth: Int?
    public let pixelHeight: Int?

    public init(location: ChatContentRef, mediaType: String, byteCount: Int, pixelWidth: Int?, pixelHeight: Int?) {
        self.location = location
        self.mediaType = mediaType
        self.byteCount = byteCount
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }
}
