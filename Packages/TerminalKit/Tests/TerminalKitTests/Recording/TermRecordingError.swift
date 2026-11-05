/// Why a `.termrec` text could not be decoded, or a recording could not be encoded or written. Line numbers are
/// 1-based. No case carries a secret value.
enum TermRecordingError: Error, Equatable, Sendable {
    /// The first line does not start with `KITE-TERMREC`.
    case badMagic
    /// The format version is not `1` (the text found is kept).
    case unsupportedVersion(String)
    /// The header line `expected` (`program`, `version`, `size`, `recorded` or `events`) is missing or out of order.
    case missingHeaderLine(expected: String, line: Int)
    /// A size is zero, non-numeric or not `<rows>x<columns>`.
    case badSize(line: Int)
    /// The `recorded` value is not `YYYY-MM-DD`.
    case badDate(line: Int)
    /// An output payload is not valid base64.
    case badBase64(line: Int)
    /// An output event has no bytes (policy: output events always carry at least one byte).
    case emptyOutput(line: Int)
    /// An event time is smaller than the one before it.
    case decreasingTime(line: Int)
    /// An event line starts with something other than `o` or `r`.
    case unknownEventKind(line: Int)
    /// An event line does not have exactly three fields, or its time is not a non-negative integer.
    case malformedEvent(line: Int)
    /// The text ends before the `end` line.
    case missingEnd
    /// Something follows the `end` line.
    case trailingContent(line: Int)
    /// A header value to encode contains a line break.
    case newlineInHeader(field: String)
    /// After scrubbing, a secret or a user path is still present; nothing was written.
    case unscrubbedSecret
}
