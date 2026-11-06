import CoreKit

/// One diff tab's identity: a file on one side. There is one tab per key.
struct DiffTabKey: Sendable, Hashable {
    let path: GitRepositoryPath
    /// Rename source (staged renames); `nil` otherwise. It is not part of what makes two tabs the same.
    let originalPath: GitRepositoryPath?
    let side: DiffTabSide

    static func == (lhs: DiffTabKey, rhs: DiffTabKey) -> Bool {
        lhs.path == rhs.path && lhs.side == rhs.side
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(path)
        hasher.combine(side)
    }

    init(path: GitRepositoryPath, originalPath: GitRepositoryPath? = nil, side: DiffTabSide) {
        self.path = path
        self.originalPath = originalPath
        self.side = side
    }

    init(row: GitChangeRow) {
        self.init(
            path: row.repositoryPath, originalPath: row.originalRepositoryPath, side: DiffTabSide(section: row.section)
        )
    }

    /// The request for the service; `nil` for a conflict.
    var request: GitDiffRequest? {
        side.source.map { GitDiffRequest(path: path, originalPath: originalPath, source: $0) }
    }
}
