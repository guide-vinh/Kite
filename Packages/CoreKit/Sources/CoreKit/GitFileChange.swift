/// One entry of `git status`.
///
/// Git reports paths as raw bytes, which need not be valid UTF-8. `pathBytes` / `originalPathBytes` keep those
/// exact bytes (use them to reach the file on disk); `path` / `originalPath` are the display form.
public struct GitFileChange: Sendable, Equatable {
    /// Display form of the repository-relative path: exactly the reported path when it is valid UTF-8
    /// (never unquoted), otherwise a lossy decode with U+FFFD for each invalid sequence.
    public var path: String
    /// The exact bytes git reported for the path.
    public var pathBytes: [UInt8]
    /// Display form of the source path of a rename or copy (same rules as `path`); `nil` otherwise.
    public var originalPath: String?
    /// The exact bytes git reported for the source path of a rename or copy; `nil` otherwise.
    public var originalPathBytes: [UInt8]?
    /// Status of the index (staged) side.
    public var indexStatus: GitFileStatus
    /// Status of the worktree (unstaged) side.
    public var worktreeStatus: GitFileStatus
    public var kind: GitChangeKind
    public var isSubmodule: Bool

    /// A change whose paths are valid UTF-8: the bytes are the strings' UTF-8 encoding.
    public init(
        path: String,
        originalPath: String?,
        indexStatus: GitFileStatus,
        worktreeStatus: GitFileStatus,
        kind: GitChangeKind,
        isSubmodule: Bool
    ) {
        self.path = path
        pathBytes = Array(path.utf8)
        self.originalPath = originalPath
        originalPathBytes = originalPath.map { Array($0.utf8) }
        self.indexStatus = indexStatus
        self.worktreeStatus = worktreeStatus
        self.kind = kind
        self.isSubmodule = isSubmodule
    }

    /// A change from the exact path bytes git reported; the display strings are decoded from them (lossy only
    /// when the bytes are not valid UTF-8).
    public init(
        pathBytes: [UInt8],
        originalPathBytes: [UInt8]?,
        indexStatus: GitFileStatus,
        worktreeStatus: GitFileStatus,
        kind: GitChangeKind,
        isSubmodule: Bool
    ) {
        path = String(decoding: pathBytes, as: UTF8.self)
        self.pathBytes = pathBytes
        originalPath = originalPathBytes.map { String(decoding: $0, as: UTF8.self) }
        self.originalPathBytes = originalPathBytes
        self.indexStatus = indexStatus
        self.worktreeStatus = worktreeStatus
        self.kind = kind
        self.isSubmodule = isSubmodule
    }
}
