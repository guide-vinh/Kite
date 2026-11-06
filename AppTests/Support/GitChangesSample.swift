import CoreKit
import Foundation
@testable import Kite

/// The design's Changes samples (G05, G07) for the renders of `GitChangesSnapshotTests`.
enum GitChangesSample {
    private typealias Factory = GitStatusFactory

    private static let feature = GitHead.branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f")
    static let wordCounter = "Packages/EditorKit/Sources/WordCounter.swift"
    static let statusParser = "Packages/GitKit/Sources/StatusParser.swift"
    static let notes = "docs/notes.txt"
    static let package = "Packages/TerminalKit/Package.resolved"

    /// G05: Staged, Changes and Untracked, one file in both Staged and Changes, plus a submodule.
    static var all: GitRepositoryStatus {
        status(staged + changes + untracked + [submodule])
    }

    /// Nothing staged: the "Nothing staged" row.
    static var nothingStaged: GitRepositoryStatus {
        status(changes + untracked)
    }

    /// G07: a merge with two conflicts, nothing staged, one change.
    static var merge: GitRepositoryStatus {
        status([
            Factory.change(package, kind: .unmerged),
            Factory.change(statusParser, kind: .unmerged),
            Factory.change("docs/CHANGELOG.md", worktree: .modified),
        ], operation: .merging)
    }

    /// Enough rows to scroll the panel.
    static var long: GitRepositoryStatus {
        status((1 ... 40).map { Factory.change("Packages/GitKit/Sources/File\($0).swift", worktree: .modified) })
    }

    /// Nothing ahead of an upstream: the last commit is pushed.
    static var pushed: GitRepositoryStatus {
        GitStatusFactory.status(
            head: feature, aheadBehind: GitAheadBehind(ahead: 0, behind: 0), changes: staged,
            root: SnapshotProject.root
        )
    }

    /// A branch with no upstream.
    static var noUpstream: GitRepositoryStatus {
        GitStatusFactory.status(head: feature, aheadBehind: nil, changes: staged, root: SnapshotProject.root)
    }

    static var clean: GitRepositoryStatus {
        status([])
    }

    /// 24 added and 2 removed lines.
    static var diff: GitFileDiff {
        let added = (1 ... 24).map { GitDiffLine(kind: .addition, text: "a", oldLineNumber: nil, newLineNumber: $0) }
        let removed = (1 ... 2).map { GitDiffLine(kind: .deletion, text: "r", oldLineNumber: $0, newLineNumber: nil) }
        let hunk = GitDiffHunk(oldStart: 1, oldCount: 2, newStart: 1, newCount: 24, heading: "", lines: removed + added)
        return GitFileDiff(change: .modified, hunks: [hunk])
    }

    private static var staged: [GitFileChange] {
        [
            Factory.change(wordCounter, index: .modified, worktree: .modified),
            Factory.change("App/New.swift", index: .added),
        ]
    }

    private static var changes: [GitFileChange] {
        [
            Factory.change(statusParser, worktree: .modified),
            Factory.change("docs/Old.md", worktree: .deleted),
            Factory.change(
                "Packages/Renamed.swift", index: .renamed, worktree: .modified, kind: .renamedOrCopied,
                originalPath: "Packages/Old.swift"
            ),
        ]
    }

    private static var untracked: [GitFileChange] {
        [
            Factory.change(notes, worktree: .untracked, kind: .untracked),
            Factory.change("App/Resources/icon@2x.png", worktree: .untracked, kind: .untracked),
        ]
    }

    private static var submodule: GitFileChange {
        Factory.change("vendor/SwiftTerm", worktree: .modified, isSubmodule: true)
    }

    private static func status(_ changes: [GitFileChange], operation: GitOperation = .none) -> GitRepositoryStatus {
        Factory.status(
            head: feature, aheadBehind: GitAheadBehind(ahead: 2, behind: 1), changes: changes, operation: operation,
            root: SnapshotProject.root
        )
    }
}
