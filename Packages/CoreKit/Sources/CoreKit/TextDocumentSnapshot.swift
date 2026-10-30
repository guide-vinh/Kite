import Foundation

/// The decoded contents of a text file at one point in time.
public struct TextDocumentSnapshot: Sendable, Equatable {
    public let url: URL
    /// The text without a byte order mark. Line breaks are `\n` unless `format.lineEnding` is `mixed`, in which case
    /// the text is exactly as stored.
    public let text: String
    public let format: TextFileFormat
    /// The file's state when it was read.
    public let fingerprint: FileFingerprint
    /// `true` exactly when `readOnlyReason` is set.
    public let isReadOnly: Bool
    public let readOnlyReason: ReadOnlyReason?

    public init(
        url: URL,
        text: String,
        format: TextFileFormat,
        fingerprint: FileFingerprint,
        readOnlyReason: ReadOnlyReason?
    ) {
        self.url = url
        self.text = text
        self.format = format
        self.fingerprint = fingerprint
        isReadOnly = readOnlyReason != nil
        self.readOnlyReason = readOnlyReason
    }
}
