import Foundation

/// Where a problem's printed path leads (step 47, FR-RUN-08): an existing regular file inside the project, or why not.
enum ProblemLocation: Sendable, Equatable {
    /// The file to open; `relativePath` is its path from the project root (the row's help).
    case file(URL, relativePath: String)
    /// Nothing opens; the row is dimmed and its help says why.
    case unresolved(ProblemUnresolvedReason)

    var url: URL? {
        guard case let .file(url, _) = self else {
            return nil
        }
        return url
    }
}
