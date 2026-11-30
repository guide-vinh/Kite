/// How large a project icon may be read and decoded (`ProjectIconProviding`). Values are injected by the composition
/// root.
public struct ProjectIconLimits: Sendable, Equatable, Hashable {
    /// The decoded icon's longest side, in pixels (the largest avatar at its largest scale on a Retina screen).
    public let pixelSize: Int
    /// Larger files are skipped without being read.
    public let maxFileSize: Int64
    /// Images with more pixels (width × height, from the file's header) are skipped without being decoded.
    public let maxPixelCount: Int

    public init(pixelSize: Int, maxFileSize: Int64, maxPixelCount: Int) {
        self.pixelSize = pixelSize
        self.maxFileSize = maxFileSize
        self.maxPixelCount = maxPixelCount
    }
}
