import CoreKit
import Foundation

/// Worktree models for the G5 view model tests (invented paths, never touched on disk).
enum WorktreeFixtures {
    static let main = URL(filePath: "/work/Kite", directoryHint: .isDirectory)
    static let container = URL(filePath: "/work/Kite-worktrees", directoryHint: .isDirectory)
    static let linked = container.appending(path: "ai-session-1", directoryHint: .isDirectory)
    static let head = commit("1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b")

    static func commit(_ hex: String) -> GitCommitID? {
        do {
            return try GitCommitID(hex: hex)
        } catch {
            return nil // Every fixture id is valid; a typo shows up as a nil head in the test that uses it.
        }
    }

    static func mainWorktree(branch: String? = "main") -> GitWorktree {
        GitWorktree(path: main, head: head, branch: branch, isMain: true, isDetached: branch == nil)
    }

    static func linkedWorktree(branch: String = "ai-session-1", locked: String? = nil, isLocked: Bool = false)
        -> GitWorktree
    {
        GitWorktree(path: linked, head: head, branch: branch, isMain: false, lockReason: locked, isLocked: isLocked)
    }

    static func context(
        currentBranch: String? = "main",
        branches: [String] = ["main"],
        folders: [String] = [],
        isSubmodule: Bool = false,
        linked: Bool = false
    ) -> GitWorktreeContext {
        GitWorktreeContext(
            mainWorktree: main,
            containerFolder: container,
            currentBranch: currentBranch,
            isSubmodule: isSubmodule,
            isBare: false,
            existingBranches: branches,
            existingFolderNames: folders,
            suggestedBranch: "ai-session-1",
            worktrees: [mainWorktree(branch: currentBranch)] + (linked ? [linkedWorktree()] : [])
        )
    }

    static func check(
        changed: [String] = [], unmerged: Int = 0, base: String? = "main", isMain: Bool = false,
        locked: String? = nil, isLocked: Bool = false
    ) -> GitWorktreeRemovalCheck {
        let worktree = isMain ? mainWorktree() : linkedWorktree(locked: locked, isLocked: isLocked)
        return GitWorktreeRemovalCheck(
            worktree: worktree, changedFiles: changed.map(GitRepositoryPath.init), base: base,
            unmergedCommitCount: unmerged
        )
    }
}
