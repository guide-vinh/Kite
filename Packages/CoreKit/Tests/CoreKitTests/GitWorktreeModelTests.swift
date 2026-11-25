@testable import CoreKit
import Foundation
import Testing

/// `GitCommitID` and the removal check's derived answers.
struct GitWorktreeModelTests {
    private static let hex = String(repeating: "ab", count: 20)

    private func worktree(isMain: Bool = false, isLocked: Bool = false, reason: String? = nil) throws -> GitWorktree {
        try GitWorktree(
            path: URL(fileURLWithPath: "/w/x", isDirectory: true), head: GitCommitID(hex: Self.hex), branch: "x",
            isMain: isMain, lockReason: reason, isLocked: isLocked
        )
    }

    @Test(arguments: [String(repeating: "a", count: 40), String(repeating: "0123456789abcdef", count: 4)])
    func commitIDAcceptsSHA1AndSHA256(_ hex: String) throws {
        #expect(try GitCommitID(hex: hex).hex == hex)
        #expect(try GitCommitID(hex: hex).description == hex)
        #expect(try !GitCommitID(hex: hex).isNull)
    }

    @Test(arguments: ["", String(repeating: "a", count: 39), String(repeating: "A", count: 40), "HEAD"])
    func commitIDRejectsEverythingElse(_ hex: String) {
        #expect(throws: GitError.parseFailed(detail: "invalid object id")) {
            try GitCommitID(hex: hex)
        }
    }

    @Test func nullCommitID() throws {
        #expect(try GitCommitID(hex: String(repeating: "0", count: 40)).isNull)
        #expect(try GitCommitID(hex: String(repeating: "0", count: 64)).isNull)
    }

    @Test func cleanMergedWorktreeCanGo() throws {
        let check = try GitWorktreeRemovalCheck(
            worktree: worktree(), changedFiles: [], base: "main", unmergedCommitCount: 0
        )
        #expect(check.refusalReasons.isEmpty)
        #expect(check.canRemoveWithoutForce)
        #expect(check.canRemoveDiscardingChanges)
        #expect(!check.baseUnknown)
    }

    @Test func everyReasonIsListedInOrder() throws {
        let check = try GitWorktreeRemovalCheck(
            worktree: worktree(isMain: true, isLocked: true, reason: "usb"),
            changedFiles: [GitRepositoryPath("a"), GitRepositoryPath("b")], base: "main", unmergedCommitCount: 3
        )
        #expect(check.refusalReasons == [
            .mainWorktree, .locked(reason: "usb"), .uncommittedChanges(fileCount: 2), .unmergedCommits(count: 3),
        ])
        #expect(!check.canRemoveWithoutForce)
        #expect(!check.canRemoveDiscardingChanges)
    }

    @Test func dirtyOrUnmergedCanGoOnlyWhenDiscarding() throws {
        let dirty = try GitWorktreeRemovalCheck(
            worktree: worktree(), changedFiles: [GitRepositoryPath("a")], base: nil, unmergedCommitCount: 0
        )
        #expect(dirty.baseUnknown)
        #expect(!dirty.canRemoveWithoutForce)
        #expect(dirty.canRemoveDiscardingChanges)
        let locked = try GitWorktreeRemovalCheck(
            worktree: worktree(isLocked: true), changedFiles: [], base: "main", unmergedCommitCount: 0
        )
        #expect(locked.refusalReasons == [.locked(reason: nil)])
        #expect(!locked.canRemoveDiscardingChanges)
    }

    /// Uncommitted files need `.discardingChanges`; a clean tree with unmerged commits needs only
    /// `.keepingUnmergedCommits`; main and locked need a consent that does not exist.
    @Test func theRequiredConsentNamesWhatIsLost() throws {
        func check(
            changed: [String] = [], unmerged: Int = 0, isMain: Bool = false, isLocked: Bool = false
        ) throws -> GitWorktreeRemovalCheck {
            try GitWorktreeRemovalCheck(
                worktree: worktree(isMain: isMain, isLocked: isLocked),
                changedFiles: changed.map { GitRepositoryPath($0) }, base: "main", unmergedCommitCount: unmerged
            )
        }
        #expect(try check().requiredConsent == .clean)
        #expect(try check(unmerged: 2).requiredConsent == .keepingUnmergedCommits)
        #expect(try check(changed: ["a"]).requiredConsent == .discardingChanges)
        #expect(try check(changed: ["a"], unmerged: 2).requiredConsent == .discardingChanges)
        #expect(try check(isMain: true).requiredConsent == nil)
        #expect(try check(changed: ["a"], isLocked: true).requiredConsent == nil)
    }
}
