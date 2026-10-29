import CoreKit
import Testing

struct GitStatusGroupsTests {
    private func change(
        _ path: String,
        _ index: GitFileStatus,
        _ worktree: GitFileStatus,
        _ kind: GitChangeKind
    ) -> GitFileChange {
        GitFileChange(
            path: path, originalPath: nil, indexStatus: index,
            worktreeStatus: worktree, kind: kind, isSubmodule: false
        )
    }

    @Test func groupsMixedChangesPreservingOrder() {
        let stagedOnly = change("staged.txt", .added, .unmodified, .ordinary)
        let both = change("both.txt", .modified, .modified, .ordinary)
        let unstagedOnly = change("unstaged.txt", .unmodified, .deleted, .ordinary)
        let renamed = change("renamed.txt", .renamed, .modified, .renamedOrCopied)
        let conflict = change("conflict.txt", .updatedButUnmerged, .updatedButUnmerged, .unmerged)
        let untracked = change("new.txt", .untracked, .untracked, .untracked)
        let ignored = change("build/", .ignored, .ignored, .ignored)
        let status = GitStatus(
            branch: nil,
            changes: [stagedOnly, ignored, both, conflict, unstagedOnly, untracked, renamed]
        )

        #expect(status.staged == [stagedOnly, both, renamed])
        #expect(status.unstaged == [both, unstagedOnly, renamed])
        #expect(status.untracked == [untracked])
        #expect(status.conflicted == [conflict])
    }

    @Test func emptyStatusHasEmptyGroups() {
        let status = GitStatus(branch: nil, changes: [])
        #expect(status.staged.isEmpty)
        #expect(status.unstaged.isEmpty)
        #expect(status.untracked.isEmpty)
        #expect(status.conflicted.isEmpty)
    }
}
