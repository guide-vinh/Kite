import CoreKit
import Foundation

/// The prompt label and `git status -s` listing a shell would print for a fixture's status, so a render's terminal
/// sample agrees with the window beside it (brief 43 Peer 6 item 2: the sample said `(main ↑2)` and three changes
/// while the window showed `main`, no changes, no upstream). Colours as git's defaults: index letter green, worktree
/// letter and `??` red.
enum SampleGitStatusText {
    /// The number of hex digits a detached HEAD shows (`git rev-parse --short`).
    static let shortOIDLength = 7

    /// The prompt's version control part without colour, e.g. `(main)`, `(main ↑2 ↓1)`, `(1a2b3c4|MERGING)`; `nil`
    /// when the status has no branch line (the prompt then shows none).
    static func promptLabel(for status: GitRepositoryStatus) -> String? {
        guard let branch = status.status.branch else {
            return nil
        }
        var parts: [String] = []
        switch branch.head {
        case let .branch(name, _), let .unborn(name):
            parts.append(name)
        case let .detached(oid):
            parts.append(String(oid.prefix(shortOIDLength)))
        }
        if let counts = branch.aheadBehind {
            if counts.ahead > 0 {
                parts.append("↑\(counts.ahead)")
            }
            if counts.behind > 0 {
                parts.append("↓\(counts.behind)")
            }
        }
        let operation = switch status.operation {
        case .none: ""
        case .merging: "|MERGING"
        case .rebasing: "|REBASE"
        }
        return "(" + parts.joined(separator: " ") + operation + ")"
    }

    /// One `git status -s` line per change (none for a clean tree), each as (status letters, path text).
    static func shortLines(for status: GitRepositoryStatus) -> [(index: String, worktree: String, path: String)] {
        status.status.changes.compactMap { change in
            switch change.kind {
            case .ignored:
                return nil
            case .untracked:
                return ("?", "?", change.path)
            case .ordinary, .renamedOrCopied, .unmerged:
                let path = change.originalPath.map { "\($0) -> \(change.path)" } ?? change.path
                return (letter(change.indexStatus), letter(change.worktreeStatus), path)
            }
        }
    }

    private static func letter(_ status: GitFileStatus) -> String {
        switch status {
        case .unmodified: " "
        case .modified: "M"
        case .typeChanged: "T"
        case .added: "A"
        case .deleted: "D"
        case .renamed: "R"
        case .copied: "C"
        case .updatedButUnmerged: "U"
        case .untracked: "?"
        case .ignored: "!"
        }
    }
}
