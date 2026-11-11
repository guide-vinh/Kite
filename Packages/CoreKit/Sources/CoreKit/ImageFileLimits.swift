/// Size limits for decoding an image file. Values are injected by the composition root.
public struct ImageFileLimits: Sendable, Equatable, Hashable {
    /// Larger files are not read at all (`ImageFileLoadResult.tooLarge`).
    public let maxFileSize: Int64
    /// Images with more pixels (width × height) are not decoded (`ImageFileLoadResult.tooLarge`).
    public let maxPixelCount: Int

    public init(maxFileSize: Int64, maxPixelCount: Int) {
        self.maxFileSize = maxFileSize
        self.maxPixelCount = maxPixelCount
    }
}
