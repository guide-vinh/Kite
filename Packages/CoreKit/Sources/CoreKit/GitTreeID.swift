/// A validated git object id of a tree: 40 (SHA-1) or 64 (SHA-256) lowercase hex digits.
public struct GitTreeID: Sendable, Hashable, CustomStringConvertible {
    /// SHA-1 object ids.
    public static let sha1Length = 40
    /// SHA-256 object ids.
    public static let sha256Length = 64

    /// The hex digits, exactly as git prints them.
    public let hex: String

    /// Validates `hex` (no surrounding whitespace).
    /// - Throws: `.parseFailed` when it is not 40 or 64 lowercase hex digits.
    public init(hex: String) throws(GitError) {
        let length = hex.utf8.count
        guard length == Self.sha1Length || length == Self.sha256Length,
              hex.utf8.allSatisfy(Self.isLowercaseHexDigit)
        else {
            throw .parseFailed(detail: "invalid object id")
        }
        self.hex = hex
    }

    public var description: String {
        hex
    }

    private static func isLowercaseHexDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
            || (UInt8(ascii: "a") ... UInt8(ascii: "f")).contains(byte)
    }
}
