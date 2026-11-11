/// The outcome of decoding an image file (`ImageFileLoading`).
public enum ImageFileLoadResult: Sendable, Equatable {
    case image(DecodedImage)
    /// Over the file size or pixel count limit: not decoded.
    case tooLarge
    /// Not an image ImageIO can decode (or an empty file).
    case undecodable
    /// The file does not exist, is not a regular file, or could not be read.
    case unreadable
}
