import CoreKit

/// What an operation really does, decided against a status read just before it runs (pure). This is where the safety
/// rules live: a path acts only if the fresh status still lists it in the expected state, so a stale list can never
/// resolve a conflict or send a file that has since been added to the Trash.
///
/// One exception: a single plain row's stage or unstage (UX1-09, `GitOptimisticMove`) is planned against the status on
/// screen, with no read first. Only stage and unstage take it, never a discard, the Trash or Mark resolved. If its git
/// step fails, one fresh read decides whether the error is shown (review B-m1, `GitChangesViewModel+Operations`).
struct GitChangesPlan: Sendable, Equatable {
    enum Step: Sendable, Equatable {
        case stage([GitRepositoryPath])
        case unstage([GitRepositoryPath])
        case stageAll
        case unstageAll
        case discard([GitRepositoryPath])
        case trash([GitRepositoryPath])
    }

    /// In order, without empty steps. The Trash comes first, right after the status it was checked against.
    let steps: [Step]
    /// Confirmed files that are no longer untracked: not moved, and the user is told.
    let skippedTrash: Int

    init(_ operation: GitChangesOperation, status: GitRepositoryStatus) {
        let changes = status.status
        switch operation {
        case let .stage(paths):
            let stageable = Set((changes.unstaged + changes.untracked).map(\.repositoryPath))
            self.init(steps: [.stage(paths.filter(stageable.contains))])
        case let .unstage(paths):
            let requested = Set(paths)
            let staged = changes.staged.filter { requested.contains($0.repositoryPath) }
            self.init(steps: [.unstage(Self.unstagePaths(staged))])
        case let .markResolved(paths):
            let conflicted = Set(changes.conflicted.map(\.repositoryPath))
            self.init(steps: [.stage(paths.filter(conflicted.contains))])
        case .stageAll:
            self.init(steps: [Self.stageAll(changes)])
        case .unstageAll:
            self.init(steps: [Self.unstageAll(status)])
        case let .discard(tracked, untracked):
            self.init(tracked: tracked, untracked: untracked, changes: changes)
        }
    }

    private init(steps: [Step], skippedTrash: Int = 0) {
        self.steps = steps.filter { !$0.isEmpty }
        self.skippedTrash = skippedTrash
    }

    private init(tracked: [GitRepositoryPath], untracked: [GitRepositoryPath], changes: GitStatus) {
        let stillUntracked = Set(changes.untracked.map(\.repositoryPath))
        let restorable = Set(changes.unstaged.filter { !$0.isSubmodule }.map(\.repositoryPath))
        let trash = untracked.filter(stillUntracked.contains)
        self.init(
            steps: [.trash(trash), .discard(tracked.filter(restorable.contains))],
            skippedTrash: untracked.count - trash.count
        )
    }

    /// `git add -A` would silently mark a conflicted file resolved, so with a conflict the paths are named.
    private static func stageAll(_ changes: GitStatus) -> Step {
        guard changes.conflicted.isEmpty else {
            return .stage((changes.unstaged + changes.untracked).map(\.repositoryPath))
        }
        return changes.unstaged.isEmpty && changes.untracked.isEmpty ? .stage([]) : .stageAll
    }

    /// `restore --staged -- .` would rewrite a conflicted entry from HEAD, so during a merge or rebase the staged paths
    /// are named and conflicted entries stay as they are.
    private static func unstageAll(_ status: GitRepositoryStatus) -> Step {
        let changes = status.status
        guard changes.conflicted.isEmpty, status.operation == .none else {
            return .unstage(unstagePaths(changes.staged))
        }
        return changes.staged.isEmpty ? .unstage([]) : .unstageAll
    }

    /// A staged rename needs both paths: the new one alone would leave the deletion of the old one staged.
    private static func unstagePaths(_ changes: [GitFileChange]) -> [GitRepositoryPath] {
        changes.flatMap { change -> [GitRepositoryPath] in
            guard change.indexStatus == .renamed, let original = change.originalRepositoryPath else {
                return [change.repositoryPath]
            }
            return [change.repositoryPath, original]
        }
    }
}

private extension GitChangesPlan.Step {
    var isEmpty: Bool {
        switch self {
        case let .stage(paths), let .unstage(paths), let .discard(paths), let .trash(paths): paths.isEmpty
        case .stageAll, .unstageAll: false
        }
    }
}
