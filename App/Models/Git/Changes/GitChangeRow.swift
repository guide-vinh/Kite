import CoreKit
import Foundation

/// One file in a git panel section: its path (renames as `original → path`), the file name and folder the row
/// shows, and its badge status.
struct GitChangeRow: Sendable, Equatable, Identifiable {
    /// The section the row is listed in.
    let section: GitSectionKind
    /// Repository-relative path, exactly as git reported it (its display form when it is not valid UTF-8).
    let path: String
    /// The exact bytes of `path`: every git and file operation uses these.
    let repositoryPath: GitRepositoryPath
    /// The exact bytes of a rename's source; `nil` otherwise.
    let originalRepositoryPath: GitRepositoryPath?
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

    /// What a truncated `Text` ends with.
    private static let ellipsis = "…"

    var id: String {
        path
    }

    /// The row's identity in the list and its selection.
    var rowID: GitChangeRowID {
        GitChangeRowID(section: section, path: repositoryPath)
    }

    /// The file's own name, also for a rename (the new name): the discard card's title.
    var baseName: String {
        Self.lastComponent(of: path)
    }

    /// The narrowest form of `directory` the row shows (`GitChangeRowFit`); measured, never drawn.
    var directoryFloor: String {
        let minimum = Limits.changeRowPathMinimumCharacters
        return directory.count > minimum ? directory.prefix(minimum) + Self.ellipsis : directory
    }

    /// What VoiceOver reads, the same however much of the row fits: name, folder, tag, then status, in `locale`'s
    /// language (the view's `\.locale`).
    func accessibilityLabel(locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        let tag = isSubmodule
            ? String(localized: "git.change.submodule", table: "Workspace", bundle: bundle, locale: locale)
            : ""
        return [fileName, directory, tag, status.label(locale: locale)].filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    /// What this row offers (hover buttons, context menu, keys).
    var actions: [GitChangeRowAction] {
        GitChangeRowAction.actions(section: section, isSubmodule: isSubmodule)
    }

    /// Review Hunks… (HUNKS): a tracked file's staged or unstaged changes. Not untracked files, whose diff is one
    /// whole-file hunk (the row's own Stage does the same), nor submodules or conflicts.
    var offersHunkReview: Bool {
        !isSubmodule && [.unstaged, .staged].contains(section)
    }

    /// The file's location: the repository root plus the row's path (for a rename, the new path). Selecting the row
    /// opens this URL in the main area.
    func url(in repositoryRoot: URL) -> URL {
        repositoryRoot.appending(path: path, directoryHint: .notDirectory)
    }

    init(change: GitFileChange, section: GitSectionKind) {
        self.section = section
        path = change.path
        repositoryPath = change.repositoryPath
        originalRepositoryPath = change.originalRepositoryPath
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

    static func renameText(from original: String, to path: String) -> String {
        String(localized: "git.rename", defaultValue: "\(original) → \(path)", table: "Workspace")
    }

    /// The part after the last "/" (git always separates with "/").
    static func lastComponent(of path: String) -> String {
        path.split(separator: "/", omittingEmptySubsequences: true).last.map(String.init) ?? path
    }

    /// Everything before the last "/", or "" at the repository root.
    static func parentDirectory(of path: String) -> String {
        var parts = path.split(separator: "/", omittingEmptySubsequences: true)
        guard parts.count > 1 else {
            return ""
        }
        parts.removeLast()
        return parts.joined(separator: "/")
    }
}
