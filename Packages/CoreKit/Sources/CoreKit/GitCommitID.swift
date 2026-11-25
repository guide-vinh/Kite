/// A validated git object id of a commit: 40 (SHA-1) or 64 (SHA-256) lowercase hex digits.
public struct GitCommitID: Sendable, Hashable, CustomStringConvertible {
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

    /// The all-zero id git prints as the HEAD of a branch without commits.
    public var isNull: Bool {
        hex.utf8.allSatisfy { $0 == UInt8(ascii: "0") }
    }

    public var description: String {
        hex
    }
}
