/// The shape of a git object id: 40 (SHA-1) or 64 (SHA-256) lowercase hex digits. Shared by `GitTreeID` and
/// `GitCommitID`.
enum GitObjectIDFormat {
    /// SHA-1 object ids.
    static let sha1Length = 40
    /// SHA-256 object ids.
    static let sha256Length = 64

    /// `hex` (no surrounding whitespace) is 40 or 64 lowercase hex digits.
    static func isValid(_ hex: String) -> Bool {
        let length = hex.utf8.count
        return (length == sha1Length || length == sha256Length) && hex.utf8.allSatisfy(isLowercaseHexDigit)
    }

    private static func isLowercaseHexDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
            || (UInt8(ascii: "a") ... UInt8(ascii: "f")).contains(byte)
    }
}
