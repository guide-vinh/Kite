/// Size limits for opening a text file. Values are injected by the composition root.
public struct TextFileLimits: Sendable, Equatable, Hashable {
    /// Larger files open read-only (`ReadOnlyReason.tooLargeToEdit`).
    public let maxEditableSize: Int64
    /// Larger files are not read at all (`TextFileLoadResult.tooLarge`).
    public let maxLoadableSize: Int64

    public init(maxEditableSize: Int64, maxLoadableSize: Int64) {
        self.maxEditableSize = maxEditableSize
        self.maxLoadableSize = maxLoadableSize
    }
}
