import CoreKit
import Foundation

/// One file in a git panel section: its path (renames as `original → path`), the file name and folder the row
/// shows, and its badge status.
struct GitChangeRow: Sendable, Equatable, Identifiable {
    /// Repository-relative path, exactly as git reported it.
    let path: String
    /// The full text of the path (the row's tooltip); renames read `original → path`.
    let displayPath: String
    /// The badge shown at the end of the row (its `label` is the spoken status).
    let status: GitChangeStatus
    /// The row's first column: the file name; a rename within one folder reads "old → new" (names only), a move
    /// between folders shows the full `displayPath`.
    let fileName: String
    /// The row's dimmed second column: the containing folder (repository-relative); empty at the root and for
    /// moves (whose `fileName` already holds both paths).
    let directory: String
    /// The entry is a submodule (§5): the row shows a "Submodule" badge at its trailing end.
    let isSubmodule: Bool
    /// The file is no longer in the working tree (deleted in the worktree, or a staged deletion): the context menu
    /// disables Reveal, Open and Open Terminal Here.
    let isMissingFromWorktree: Bool

    var id: String {
        path
    }

    /// The file's location: the repository root plus the row's path (for a rename, the new path). Selecting the row
    /// opens this URL in the main area.
    func url(in repositoryRoot: URL) -> URL {
        repositoryRoot.appending(path: path, directoryHint: .notDirectory)
    }

    init(change: GitFileChange, section: GitSectionKind) {
        path = change.path
        status = GitChangeStatus(change: change, section: section)
        isSubmodule = change.isSubmodule
        isMissingFromWorktree = change.worktreeStatus == .deleted
            || (change.indexStatus == .deleted && change.worktreeStatus == .unmodified)
        let name = Self.lastComponent(of: change.path)
        let folder = Self.parentDirectory(of: change.path)
        guard let original = change.originalPath else {
            displayPath = change.path
            fileName = name
            directory = folder
            return
        }
        displayPath = Self.renameText(from: original, to: change.path)
        if Self.parentDirectory(of: original) == folder {
            fileName = Self.renameText(from: Self.lastComponent(of: original), to: name)
            directory = folder
        } else {
            fileName = displayPath
            directory = ""
        }
    }

    private static func renameText(from original: String, to path: String) -> String {
        String(localized: "git.rename", defaultValue: "\(original) → \(path)", table: "Workspace")
    }

    /// The part after the last "/" (git always separates with "/").
    private static func lastComponent(of path: String) -> String {
        path.split(separator: "/", omittingEmptySubsequences: true).last.map(String.init) ?? path
    }

    /// Everything before the last "/", or "" at the repository root.
    private static func parentDirectory(of path: String) -> String {
        var parts = path.split(separator: "/", omittingEmptySubsequences: true)
        guard parts.count > 1 else {
            return ""
        }
        parts.removeLast()
        return parts.joined(separator: "/")
    }
}
