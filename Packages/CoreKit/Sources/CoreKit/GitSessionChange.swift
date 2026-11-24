/// One path that differs between a baseline snapshot and now.
public struct GitSessionChange: Sendable, Equatable {
    public var path: GitRepositoryPath
    /// The source path of a rename or copy; `nil` otherwise.
    public var originalPath: GitRepositoryPath?
    public var kind: GitSessionChangeKind

    public init(path: GitRepositoryPath, originalPath: GitRepositoryPath? = nil, kind: GitSessionChangeKind) {
        self.path = path
        self.originalPath = originalPath
        self.kind = kind
    }
}
