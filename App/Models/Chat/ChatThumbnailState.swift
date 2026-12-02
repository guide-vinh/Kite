import CoreKit

/// A chat thumbnail's state: decoding, shown, or not shown (the placeholder says the image is unavailable).
enum ChatThumbnailState: Equatable, Sendable {
    case loading
    case loaded(DecodedImage)
    case unavailable
}
