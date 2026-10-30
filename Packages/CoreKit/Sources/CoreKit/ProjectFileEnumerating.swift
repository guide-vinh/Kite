import Foundation

/// Lists every file and folder below a directory of a project, recursively.
public protocol ProjectFileEnumerating: Sendable {
    /// All entries strictly below `directory` (the directory itself is not part of the result), with paths relative
    /// to `root`. `directory` is `root` or a folder inside it. `.git` and everything in it are never listed.
    /// Entries with a path component starting with `.` are left out unless `options.includeHidden`.
    /// Order is unspecified.
    func entries(
        under directory: URL,
        root: URL,
        options: FileIndexOptions
    ) async throws(SearchError) -> [IndexedEntry]
}
