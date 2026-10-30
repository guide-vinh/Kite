/// How a text file is stored on disk, so a save writes it back the same way.
public struct TextFileFormat: Sendable, Equatable, Hashable {
    public let encoding: TextEncodingKind
    /// The file starts with a byte order mark (written back on save).
    public let hasByteOrderMark: Bool
    public let lineEnding: LineEnding

    public init(encoding: TextEncodingKind, hasByteOrderMark: Bool, lineEnding: LineEnding) {
        self.encoding = encoding
        self.hasByteOrderMark = hasByteOrderMark
        self.lineEnding = lineEnding
    }
}
