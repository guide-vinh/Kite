import CoreKit
import Foundation

/// Builds `GitRepositoryStatus` values for tests.
enum GitStatusFactory {
    static let root = URL(filePath: "/repo", directoryHint: .isDirectory)

    static func status(
        head: GitHead = .branch(name: "main", oid: "0123456789abcdef0123456789abcdef01234567"),
        aheadBehind: GitAheadBehind? = nil,
        changes: [GitFileChange] = [],
        operation: GitOperation = .none,
        root: URL = root
    ) -> GitRepositoryStatus {
        let branch = GitBranchInfo(
            head: head,
            upstream: aheadBehind == nil ? nil : "origin/main",
            aheadBehind: aheadBehind
        )
        return GitRepositoryStatus(
            root: root,
            status: GitStatus(branch: branch, changes: changes),
            operation: operation
        )
    }

    static func change(
        _ path: String,
        index: GitFileStatus = .unmodified,
        worktree: GitFileStatus = .unmodified,
        kind: GitChangeKind = .ordinary,
        originalPath: String? = nil,
        isSubmodule: Bool = false
    ) -> GitFileChange {
        GitFileChange(
            path: path,
            originalPath: originalPath,
            indexStatus: index,
            worktreeStatus: worktree,
            kind: kind,
            isSubmodule: isSubmodule
        )
    }
}
