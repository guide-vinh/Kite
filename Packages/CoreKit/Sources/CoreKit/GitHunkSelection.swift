/// One hunk as the diff showed it: the request that produced the diff (path, rename source, side), the file's
/// parsed diff (kind of change, modes) and the hunk itself.
public struct GitHunkSelection: Sendable, Equatable {
    public var request: GitDiffRequest
    public var file: GitFileDiff
    public var hunk: GitDiffHunk

    public init(request: GitDiffRequest, file: GitFileDiff, hunk: GitDiffHunk) {
        self.request = request
        self.file = file
        self.hunk = hunk
    }
}
