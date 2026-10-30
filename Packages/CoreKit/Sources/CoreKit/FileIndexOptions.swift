/// Which entries a project file index contains. Mirrors the file tree's toggles, so what the tree can show is what
/// Quick Open can find. `.git` is always excluded.
public struct FileIndexOptions: Sendable, Equatable, Hashable {
    /// Include entries with a path component starting with `.` (and, in the file system walk, the hidden file flag).
    public var includeHidden: Bool
    /// Leave out paths git ignores (`.gitignore`, `info/exclude`, `core.excludesFile`) when the root is in a
    /// repository.
    public var respectsGitignore: Bool

    public init(includeHidden: Bool = false, respectsGitignore: Bool = true) {
        self.includeHidden = includeHidden
        self.respectsGitignore = respectsGitignore
    }
}
