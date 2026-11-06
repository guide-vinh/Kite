import CoreKit
@testable import Kite
import Testing

/// What an operation does against a fresh status: brief 29B round 2, requirements 3 to 8.
struct GitChangesPlanTests {
    private typealias Factory = GitStatusFactory
    private static let modified = Factory.change("m.txt", worktree: .modified)
    private static let staged = Factory.change("s.txt", index: .modified)
    private static let untracked = Factory.change("u.txt", worktree: .untracked, kind: .untracked)
    private static let conflicted = Factory.change("c.txt", kind: .unmerged)
    private static let renamed = Factory.change(
        "new.txt", index: .renamed, kind: .renamedOrCopied, originalPath: "old.txt"
    )

    private func paths(_ names: String...) -> [GitRepositoryPath] {
        names.map(GitRepositoryPath.init)
    }

    private func status(_ changes: GitFileChange..., operation: GitOperation = .none) -> GitRepositoryStatus {
        Factory.status(changes: changes, operation: operation)
    }

    @Test func stageAllWithoutAConflictIsOneAdd() {
        let plan = GitChangesPlan(.stageAll, status: status(Self.modified, Self.untracked))
        #expect(plan.steps == [.stageAll])
    }

    @Test func stageAllWithAConflictNamesThePathsAndLeavesTheConflict() {
        let plan = GitChangesPlan(.stageAll, status: status(Self.modified, Self.untracked, Self.conflicted))
        #expect(plan.steps == [.stage(paths("m.txt", "u.txt"))])
    }

    @Test func unstageAllDuringAMergeNamesThePaths() {
        let plan = GitChangesPlan(.unstageAll, status: status(Self.staged, operation: .merging))
        #expect(plan.steps == [.unstage(paths("s.txt"))])
    }

    @Test func unstageAllWithAConflictNamesThePaths() {
        let plan = GitChangesPlan(.unstageAll, status: status(Self.staged, Self.conflicted))
        #expect(plan.steps == [.unstage(paths("s.txt"))])
    }

    @Test func unstageAllOtherwiseIsOneCommandAndNothingStagedIsNothing() {
        #expect(GitChangesPlan(.unstageAll, status: status(Self.staged)).steps == [.unstageAll])
        #expect(GitChangesPlan(.unstageAll, status: status(Self.modified)).steps.isEmpty)
    }

    @Test func aStagedRenamePassesBothPaths() {
        let plan = GitChangesPlan(.unstage(paths("new.txt")), status: status(Self.renamed))
        #expect(plan.steps == [.unstage(paths("new.txt", "old.txt"))])
        let all = GitChangesPlan(.unstageAll, status: status(Self.renamed, operation: .rebasing))
        #expect(all.steps == [.unstage(paths("new.txt", "old.txt"))])
    }

    @Test func aStaleStageNeverResolvesAConflict() {
        let plan = GitChangesPlan(.stage(paths("c.txt", "m.txt")), status: status(Self.conflicted, Self.modified))
        #expect(plan.steps == [.stage(paths("m.txt"))])
    }

    @Test func markResolvedStagesOnlyWhatIsStillConflicted() {
        let plan = GitChangesPlan(
            .markResolved(paths("c.txt", "m.txt")),
            status: status(Self.conflicted, Self.modified)
        )
        #expect(plan.steps == [.stage(paths("c.txt"))])
    }

    @Test func theGateSkipsAPathThatIsNoLongerUntracked() {
        let added = Factory.change("u.txt", index: .added)
        let plan = GitChangesPlan(.discard(tracked: [], untracked: paths("u.txt", "v.txt")), status: status(added))
        #expect(plan.steps.isEmpty)
        #expect(plan.skippedTrash == 2)
    }

    @Test func theTrashComesFirstAndTrackedFilesAreRestored() {
        let plan = GitChangesPlan(
            .discard(tracked: paths("m.txt"), untracked: paths("u.txt")), status: status(Self.modified, Self.untracked)
        )
        #expect(plan.steps == [.trash(paths("u.txt")), .discard(paths("m.txt"))])
        #expect(plan.skippedTrash == 0)
    }

    @Test func aDiscardLeavesAPathThatConflictsOrIsASubmoduleAlone() {
        let submodule = Factory.change("sub", worktree: .modified, isSubmodule: true)
        let plan = GitChangesPlan(
            .discard(tracked: paths("c.txt", "sub"), untracked: []), status: status(Self.conflicted, submodule)
        )
        #expect(plan.steps.isEmpty)
    }

    /// The bytes decide, not the display form: two names that differ only in invalid bytes stay apart.
    @Test func exactBytesReachTheStep() {
        let bytes: [UInt8] = [0x61, 0xFF]
        let change = GitFileChange(
            pathBytes: bytes, originalPathBytes: nil, indexStatus: .unmodified, worktreeStatus: .modified,
            kind: .ordinary, isSubmodule: false
        )
        let path = GitRepositoryPath(bytes: bytes)
        #expect(GitChangesPlan(.stage([path]), status: status(change)).steps == [.stage([path])])
    }
}
