public extension GitFileChange {
    /// The exact path bytes of this change, for the git services that act on it.
    var repositoryPath: GitRepositoryPath {
        GitRepositoryPath(bytes: pathBytes)
    }

    /// The exact source path bytes of a rename or copy; `nil` otherwise.
    var originalRepositoryPath: GitRepositoryPath? {
        originalPathBytes.map { GitRepositoryPath(bytes: $0) }
    }
}
