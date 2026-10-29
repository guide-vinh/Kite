import CoreKit

extension GitFileChange {
    /// Short constructor for expected values in tests.
    static func make(
        _ path: String,
        _ index: GitFileStatus,
        _ worktree: GitFileStatus,
        kind: GitChangeKind = .ordinary,
        originalPath: String? = nil,
        isSubmodule: Bool = false
    ) -> GitFileChange {
        GitFileChange(
            path: path, originalPath: originalPath, indexStatus: index,
            worktreeStatus: worktree, kind: kind, isSubmodule: isSubmodule
        )
    }

    static func untracked(_ path: String) -> GitFileChange {
        make(path, .untracked, .untracked, kind: .untracked)
    }
}
