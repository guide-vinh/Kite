import CoreKit
import Foundation

/// What an open project is as a worktree (G5): read from `GitWorktreeManaging.context(for:)` when its workspace is
/// made and after a worktree is added or removed (`ProjectWorktreeFacts`). The rail (G5-C) and the worktree commands
/// read it; nothing polls.
struct ProjectWorktreeFact: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        /// The folder is not inside a git repository.
        case notRepository
        /// The main worktree (or a bare repository): never removable.
        case main
        /// A linked worktree (`git worktree add`): removable through Remove Worktree….
        case linked
        /// The context could not be read; the error says why (the commands show it as their reason, in the view's
        /// language).
        case failed(GitError)
    }

    var kind: Kind
    /// The top folder of the worktree that holds the project; `nil` unless `main` or `linked`.
    var worktreeFolder: URL?
    /// The repository's main worktree; `nil` unless `main` or `linked`.
    var mainWorktree: URL?
    /// The worktree's branch; `nil` when detached, bare, or not a repository.
    var branch: String?
    /// The repository is a submodule (a new worktree is refused there).
    var isSubmodule = false

    static let notRepository = ProjectWorktreeFact(kind: .notRepository)

    var isLinked: Bool {
        kind == .linked
    }

    /// The fact of `project` in `context`: the worktree whose folder holds the project (the deepest one, so a linked
    /// worktree nested in the main one's folder wins).
    init(project: URL, context: GitWorktreeContext) {
        let path = Self.comparablePath(project)
        let holder = context.worktrees
            .filter { worktree in
                let folder = Self.comparablePath(worktree.path)
                return path == folder || path.hasPrefix(folder + "/")
            }
            .max { Self.comparablePath($0.path).count < Self.comparablePath($1.path).count }
        kind = holder.map { $0.isMain ? .main : .linked } ?? .main
        worktreeFolder = holder?.path ?? context.mainWorktree
        mainWorktree = context.mainWorktree
        branch = holder?.branch
        isSubmodule = context.isSubmodule
    }

    init(kind: Kind) {
        self.kind = kind
    }

    /// The path in one canonical spelling (links resolved, `/var` as `/private/var`), without a trailing `/`, also for
    /// a folder that is gone (a removed worktree): its nearest existing ancestor is resolved and the rest appended, so
    /// git's path and a project's URL compare equal before and after the folder is deleted.
    static func comparablePath(_ url: URL) -> String {
        var base = url.standardizedFileURL
        var rest: [String] = []
        while !FileManager.default.fileExists(atPath: base.path(percentEncoded: false)), base.pathComponents.count > 1 {
            rest.insert(base.lastPathComponent, at: 0)
            base = base.deletingLastPathComponent()
        }
        let canonical: String?
        do {
            canonical = try base.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
        } catch {
            canonical = nil // An unreadable ancestor: its plain path is still a stable spelling.
        }
        let path = ([canonical ?? base.path(percentEncoded: false)] + rest).joined(separator: "/")
            .replacingOccurrences(of: "//", with: "/")
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
