/// What loading a file produced.
public enum TextFileLoadResult: Sendable, Equatable {
    /// A text file, decoded.
    case text(TextDocumentSnapshot)
    /// Not text (NUL bytes, invalid UTF-8, BOM-less UTF-16); `size` in bytes.
    case binary(size: Int64)
    /// Larger than `TextFileLimits.maxLoadableSize`; the file was not read.
    case tooLarge(size: Int64)
}
