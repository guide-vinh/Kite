import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX1-09, the pure part: which operations move a row at once, and the status they show (the row on its new side, where
/// git will list it).
struct GitOptimisticMoveTests {
    typealias Factory = GitStatusFactory

    private static let changes = [
        Factory.change("a.txt", index: .modified),
        Factory.change("both.txt", index: .modified, worktree: .modified),
        Factory.change("gone.txt", worktree: .deleted),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("new.txt", index: .added),
        Factory.change("c.txt", kind: .unmerged),
        Factory.change("lib", worktree: .modified, isSubmodule: true),
        Factory.change("to.txt", index: .renamed, kind: .renamedOrCopied, originalPath: "from.txt"),
        Factory.change("b.txt", worktree: .untracked, kind: .untracked),
        Factory.change("z.txt", worktree: .untracked, kind: .untracked),
        Factory.change("nested/", worktree: .untracked, kind: .untracked),
    ]

    private static let status = Factory.status(changes: changes)

    private func moved(_ operation: GitChangesOperation) -> GitStatusPresentation? {
        GitOptimisticMove.status(after: operation, in: Self.status).map(GitStatusPresentation.init(status:))
    }

    private func paths(_ presentation: GitStatusPresentation?, _ kind: GitSectionKind) -> [String] {
        presentation?.rows(in: kind).map(\.path) ?? []
    }

    @Test func stagingAModifiedFileMovesItToStagedInPathOrder() {
        let shown = moved(.stage([GitRepositoryPath("m.txt")]))
        #expect(paths(shown, .staged) == ["a.txt", "both.txt", "m.txt", "new.txt", "to.txt"])
        #expect(!paths(shown, .unstaged).contains("m.txt"))
        let expected = GitChangeStatus(change: Factory.change("m.txt", index: .modified), section: .staged)
        #expect(shown?.rows(in: .staged).first { $0.path == "m.txt" }?.status == expected)
    }

    @Test func stagingAWorktreeDeletionStagesTheDeletion() {
        let shown = moved(.stage([GitRepositoryPath("gone.txt")]))
        let row = shown?.rows(in: .staged).first { $0.path == "gone.txt" }
        #expect(row != nil)
        #expect(row?.isMissingFromWorktree == true)
    }

    /// An untracked file joins the tracked entries, in path order, as git will list it.
    @Test func stagingAnUntrackedFileAddsIt() {
        let result = GitOptimisticMove.status(after: .stage([GitRepositoryPath("b.txt")]), in: Self.status)
        let shown = result.map(GitStatusPresentation.init(status:))
        #expect(paths(shown, .staged) == ["a.txt", "b.txt", "both.txt", "new.txt", "to.txt"], "\"b.\" < \"bo\"")
        let added = result?.status.changes.first { $0.path == "b.txt" }
        #expect(added?.kind == .ordinary && added?.indexStatus == .added && added?.worktreeStatus == .unmodified)
        #expect(paths(shown, .untracked) == ["z.txt", "nested/"])
    }

    @Test func unstagingAModifiedFileMovesItToChanges() {
        let shown = moved(.unstage([GitRepositoryPath("a.txt")]))
        #expect(paths(shown, .unstaged) == ["a.txt", "both.txt", "gone.txt", "m.txt", "lib"])
        #expect(!paths(shown, .staged).contains("a.txt"))
    }

    /// A staged new file becomes untracked again, among the untracked files in path order.
    @Test func unstagingAnAddedFileMakesItUntracked() {
        let shown = moved(.unstage([GitRepositoryPath("new.txt")]))
        #expect(paths(shown, .untracked) == ["b.txt", "new.txt", "z.txt", "nested/"], "before the first later path")
        #expect(!paths(shown, .staged).contains("new.txt"))
    }

    @Test(arguments: [
        GitChangesOperation.stage([GitRepositoryPath("m.txt"), GitRepositoryPath("gone.txt")]), // Several rows.
        .stage([GitRepositoryPath("both.txt")]), // Listed twice (Staged and Changes).
        .unstage([GitRepositoryPath("both.txt")]),
        .stage([GitRepositoryPath("c.txt")]), // Conflicted.
        .markResolved([GitRepositoryPath("c.txt")]),
        .stage([GitRepositoryPath("lib")]), // Submodule.
        .unstage([GitRepositoryPath("to.txt")]), // Rename: both paths change.
        .stage([GitRepositoryPath("nested/")]), // Untracked folder.
        .stage([GitRepositoryPath("a.txt")]), // Already staged: nothing to move.
        .unstage([GitRepositoryPath("m.txt")]), // Not staged.
        .stage([GitRepositoryPath("missing.txt")]), // Not listed.
        .stageAll,
        .unstageAll,
        .discard(tracked: [GitRepositoryPath("m.txt")], untracked: []),
    ])
    func everythingElseKeepsTheStatusFirstPath(operation: GitChangesOperation) {
        #expect(GitOptimisticMove.status(after: operation, in: Self.status) == nil)
    }
}
