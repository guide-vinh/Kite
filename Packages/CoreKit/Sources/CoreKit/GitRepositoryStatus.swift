import Foundation

/// The status of one repository, together with where it is and whether an operation is in progress.
public struct GitRepositoryStatus: Sendable, Equatable {
    /// The repository's top-level working directory, as git reports it (absolute, symlinks resolved).
    public var root: URL
    public var status: GitStatus
    public var operation: GitOperation

    public init(root: URL, status: GitStatus, operation: GitOperation) {
        self.root = root
        self.status = status
        self.operation = operation
    }
}
