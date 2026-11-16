/// How one file name compares between folder A and folder B.
public enum PairResult: Sendable, Equatable {
    case identical
    case imageDiffers(ImageDifference)
    case textDiffers
    case sizeMismatch(PixelSize, PixelSize)
    case unreadable
}
