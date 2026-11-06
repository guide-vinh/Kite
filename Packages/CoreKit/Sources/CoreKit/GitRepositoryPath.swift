import Foundation

/// Exact bytes of a repository-relative path (as git reports them; may be non-UTF-8).
///
/// Services take paths in this form so that a lossy display string can never target the wrong file.
public struct GitRepositoryPath: Sendable, Hashable {
    public let bytes: [UInt8]

    public init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    /// The UTF-8 bytes of `path`.
    public init(_ path: String) {
        bytes = Array(path.utf8)
    }

    /// Lossy decode (U+FFFD for each invalid sequence); for display only, never to reach a file.
    public var displayString: String {
        String(decoding: bytes, as: UTF8.self)
    }

    /// Strict decode; `nil` when the bytes are not valid UTF-8.
    public var utf8String: String? {
        String(bytes: bytes, encoding: .utf8)
    }
}
