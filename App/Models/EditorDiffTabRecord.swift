import CoreKit
import Foundation

/// A remembered diff tab (DIFFRESTORE, ADR 2026-12-05 remember-diff-tabs): the file's repository path as git's bytes,
/// a rename's source, the side and the repository the diff is read in. A "This session" diff is never remembered: its
/// trees belong to one session (`init?(key:repository:)` is `nil` for it).
struct EditorDiffTabRecord: Codable, Sendable, Equatable {
    /// The sides a remembered diff tab may show (`DiffTabSide` without the session diff).
    enum Side: String, Codable, Sendable {
        case unstaged
        case staged
        case untracked
        case conflicted
    }

    /// The repository-relative path's exact bytes (may be non-UTF-8).
    let path: Data
    /// A staged rename's source path bytes; `nil` otherwise.
    let originalPath: Data?
    let side: Side
    /// The repository the diff is read in (a worktree or the project).
    let repository: URL

    init(path: Data, originalPath: Data?, side: Side, repository: URL) {
        self.path = path
        self.originalPath = originalPath
        self.side = side
        self.repository = repository
    }

    /// The record of an open diff tab; `nil` for a session diff.
    init?(key: DiffTabKey, repository: URL) {
        guard let side = Side(key.side) else {
            return nil
        }
        self.init(
            path: Data(key.path.bytes), originalPath: key.originalPath.map { Data($0.bytes) }, side: side,
            repository: repository
        )
    }

    /// The tab's identity again.
    var key: DiffTabKey {
        DiffTabKey(
            path: GitRepositoryPath(bytes: Array(path)),
            originalPath: originalPath.map { GitRepositoryPath(bytes: Array($0)) },
            side: side.tabSide
        )
    }
}

extension EditorDiffTabRecord.Side {
    /// `nil` for the session diff.
    init?(_ side: DiffTabSide) {
        switch side {
        case .unstaged: self = .unstaged
        case .staged: self = .staged
        case .untracked: self = .untracked
        case .conflicted: self = .conflicted
        case .session: return nil
        }
    }

    var tabSide: DiffTabSide {
        switch self {
        case .unstaged: .unstaged
        case .staged: .staged
        case .untracked: .untracked
        case .conflicted: .conflicted
        }
    }
}
