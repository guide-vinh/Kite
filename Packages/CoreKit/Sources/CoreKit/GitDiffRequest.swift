/// One file's diff to compute.
public struct GitDiffRequest: Sendable, Equatable {
    public var path: GitRepositoryPath
    /// Rename source (staged renames); `nil` otherwise.
    public var originalPath: GitRepositoryPath?
    public var source: GitDiffSource

    public init(path: GitRepositoryPath, originalPath: GitRepositoryPath? = nil, source: GitDiffSource) {
        self.path = path
        self.originalPath = originalPath
        self.source = source
    }
}
