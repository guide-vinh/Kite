import Foundation

/// File sizes and size limits as the app writes them: one byte-count style everywhere, so a limit and the size of a
/// file over it use the same units. Binary (1024-based) because the limits are powers of two:
/// `Limits.maxEditableFileSize` (2 × 1024 × 1024 bytes) reads "2 MB", not "2.1 MB".
enum FileSizeText {
    /// The one style for sizes and limits.
    static let style = ByteCountFormatStyle.Style.binary

    /// `bytes` in `style`, for `locale`.
    static func string(_ bytes: Int64, locale: Locale = .current) -> String {
        bytes.formatted(.byteCount(style: style).locale(locale))
    }
}
