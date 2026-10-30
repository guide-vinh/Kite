import CoreKit

/// The result of decoding a file's bytes.
enum DecodedTextFile: Equatable {
    /// Text with line breaks normalized to `\n` (unless the format's line ending is `mixed`) and the BOM removed.
    case text(String, TextFileFormat)
    case binary
}
