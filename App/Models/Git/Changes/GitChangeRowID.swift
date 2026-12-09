import CoreKit

/// A row of the Changes list: one file can be listed in Staged and in Changes, so a path alone does not name a row.
struct GitChangeRowID: Sendable, Hashable {
    let section: GitSectionKind
    /// The exact bytes git reported.
    let path: GitRepositoryPath
}
