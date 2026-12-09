import Foundation

/// The git working tree a file from the system belongs to (ADR 2026-12-04-document-types): the nearest folder, from the
/// file's own folder up to `/`, holding a `.git` entry (a folder, or the file of a linked worktree or submodule). Pure:
/// the caller answers `hasGitEntry` from the disk; no git process runs.
enum EnclosingRepositoryRoot {
    /// The name of the entry that marks a working tree's root.
    static let gitEntryName = ".git"
    private static let fileSystemRoot = DirectoryKey(URL(filePath: "/", directoryHint: .isDirectory))

    /// The nearest folder at or above `folder` for which `hasGitEntry` holds; `nil` when none does.
    static func root(of folder: URL, hasGitEntry: (URL) -> Bool) -> URL? {
        var current = URL(filePath: DirectoryKey(folder).path, directoryHint: .isDirectory)
        while true {
            if hasGitEntry(current) {
                return current
            }
            guard DirectoryKey(current) != fileSystemRoot else {
                return nil
            }
            current = current.deletingLastPathComponent()
        }
    }
}
