import Foundation

/// One conflicting file on the refused card (git spec §3): its status letter from the current status, name and folder.
/// Pure.
struct BranchConflictRow: Sendable, Equatable, Identifiable {
    let path: String
    let fileName: String
    let directory: String
    /// The file's status, or `nil` when the status does not list it.
    let status: GitChangeStatus?

    var id: String {
        path
    }

    /// The name the file's glyph is picked by: the last part of `path` (for a rename, the new name).
    var symbolName: String {
        GitChangeRow.lastComponent(of: path)
    }

    /// The discard card's rows: each worded as the panel row shows it, a rename as "Old.swift → Renamed.swift" with
    /// its folder, a move with both paths and no folder (GITPOLISH: the card read "Renamed.swift  Packages").
    static func rows(discarding changes: [GitChangeRow]) -> [BranchConflictRow] {
        changes.map {
            BranchConflictRow(path: $0.path, fileName: $0.fileName, directory: $0.directory, status: $0.status)
        }
    }

    /// One row per file of `files`, in order; `presentation` is the last status, if any.
    static func rows(files: [String], presentation: GitStatusPresentation?) -> [BranchConflictRow] {
        let sections = presentation?.sections ?? []
        return files.map { path in
            let parts = path.split(separator: "/", omittingEmptySubsequences: true)
            let change = sections.lazy.flatMap(\.rows).first { $0.path == path }
            return BranchConflictRow(
                path: path,
                fileName: parts.last.map(String.init) ?? path,
                directory: parts.dropLast().joined(separator: "/"),
                status: change?.status
            )
        }
    }
}
