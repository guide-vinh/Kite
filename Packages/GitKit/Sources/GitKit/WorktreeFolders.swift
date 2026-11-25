import CoreKit
import Foundation

/// Where Kite puts new worktrees and how worktree folders are compared. File system only, no git.
enum WorktreeFolders {
    /// Appended to the main worktree's folder name: `<parent>/<name>-worktrees/<slug>`.
    static let containerSuffix = "-worktrees"

    /// The sibling folder holding the worktrees Kite adds for `mainWorktree`.
    static func container(for mainWorktree: URL) -> URL {
        let main = mainWorktree.standardizedFileURL
        return main.deletingLastPathComponent()
            .appendingPathComponent(main.lastPathComponent + containerSuffix, isDirectory: true)
    }

    /// Names of the entries in `container`, sorted; empty when it does not exist.
    static func names(in container: URL) -> [String] {
        // `try?` is deliberate: a missing (or unreadable) container has no names to collide with; `addWorktree` still
        // refuses a target that exists (`exists(_:)`), and creating the folder reports its own error.
        let names = try? FileManager.default.contentsOfDirectory(atPath: container.path)
        return (names ?? []).sorted()
    }

    /// Anything is at `url`, including a dangling symbolic link (no link is followed).
    static func exists(_ url: URL) -> Bool {
        // `try?` is deliberate: `attributesOfItem` throws exactly when nothing is at the path.
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    static func createContainer(_ container: URL) throws(GitError) {
        do {
            try FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
        } catch {
            throw .worktreeFolderCreationFailed
        }
    }

    /// The same folder once symbolic links (such as `/var` → `/private/var`) are resolved.
    static func same(_ lhs: URL, _ rhs: URL) -> Bool {
        canonicalPath(lhs) == canonicalPath(rhs)
    }

    private static func canonicalPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
