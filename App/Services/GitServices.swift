import CoreKit

/// The git services of one workspace, built by the composition root once the shell environment is ready.
struct GitServices: Sendable {
    let status: any GitService
    let ignore: any IgnoreChecking
    /// Find in Files inside a repository (`git grep`).
    let contentSearch: any ContentSearching
    /// The Quick Open index's source inside a repository with the .gitignore toggle on (`git ls-files`).
    let fileEnumerator: any ProjectFileEnumerating
}
