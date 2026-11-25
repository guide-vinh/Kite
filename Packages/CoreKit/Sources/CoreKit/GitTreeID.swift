/// A validated git object id of a tree: 40 (SHA-1) or 64 (SHA-256) lowercase hex digits.
public struct GitTreeID: Sendable, Hashable, CustomStringConvertible {
    /// SHA-1 object ids.
    public static let sha1Length = GitObjectIDFormat.sha1Length
    /// SHA-256 object ids.
    public static let sha256Length = GitObjectIDFormat.sha256Length

    /// The hex digits, exactly as git prints them.
    public let hex: String

    /// Validates `hex` (no surrounding whitespace).
    /// - Throws: `.parseFailed` when it is not 40 or 64 lowercase hex digits.
    public init(hex: String) throws(GitError) {
        guard GitObjectIDFormat.isValid(hex) else {
            throw .parseFailed(detail: "invalid object id")
        }
        self.hex = hex
    }

    public var description: String {
        hex
    }
}
