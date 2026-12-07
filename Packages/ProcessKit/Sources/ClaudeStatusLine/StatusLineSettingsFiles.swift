import Foundation

/// The settings files that can set `statusLine`, highest first, as Claude Code documents them (settings, "Settings
/// precedence" and "Where Claude Code keeps the local file", v2.1.211 and later): project local, shared project, user.
/// Managed settings win over `--settings` too, so they are not looked at.
///
/// The local file is at the repository's root, for a worktree at the main checkout's root, unless that root is the home
/// folder or is not the user's own; a file left in the starting folder by an older version still counts, below it.
public struct StatusLineSettingsFiles: Sendable, Equatable {
    static let folderName = ".claude"
    static let sharedFileName = "settings.json"
    static let localFileName = "settings.local.json"
    private static let gitName = ".git"
    private static let gitDirectoryPrefix = "gitdir:"
    private static let commonDirectoryFile = "commondir"
    private static let root = "/"

    public let urls: [URL]

    /// - Parameters:
    ///   - project: the folder the session was started in.
    ///   - configDirectory: `CLAUDE_CONFIG_DIR`, else `~/.claude`.
    public init(project: URL, configDirectory: URL, homeDirectory: URL) {
        let projectFolder = project.appending(path: Self.folderName, directoryHint: .isDirectory)
        var urls: [URL] = []
        if let root = Self.repositoryRoot(of: project), Self.path(root) != Self.path(project),
           Self.path(root) != Self.path(homeDirectory), Self.isOwnedByUser(root)
        {
            urls.append(root.appending(path: Self.folderName).appending(path: Self.localFileName))
        }
        urls.append(projectFolder.appending(path: Self.localFileName))
        urls.append(projectFolder.appending(path: Self.sharedFileName))
        urls.append(configDirectory.appending(path: Self.sharedFileName))
        self.urls = urls
    }

    /// The root of the repository holding `folder`: the folder with `.git`, for a linked worktree the main checkout.
    private static func repositoryRoot(of folder: URL) -> URL? {
        var current = folder.resolvingSymlinksInPath().standardizedFileURL
        while true {
            let git = current.appending(path: gitName)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: path(git), isDirectory: &isDirectory) {
                return isDirectory.boolValue ? current : mainCheckout(gitFile: git) ?? current
            }
            guard path(current) != root else {
                return nil
            }
            current = current.deletingLastPathComponent()
        }
    }

    /// The main checkout of the linked worktree whose `.git` file is `gitFile`; `nil` for a submodule or a bare main.
    private static func mainCheckout(gitFile: URL) -> URL? {
        guard let line = text(of: gitFile), line.hasPrefix(gitDirectoryPrefix) else {
            return nil
        }
        let target = line.dropFirst(gitDirectoryPrefix.count).trimmingCharacters(in: .whitespacesAndNewlines)
        let directory = URL(filePath: target, relativeTo: gitFile.deletingLastPathComponent()).standardizedFileURL
        guard let common = text(of: directory.appending(path: commonDirectoryFile)) else {
            return nil
        }
        let base = URL(filePath: path(directory), directoryHint: .isDirectory)
        let git = URL(filePath: common, relativeTo: base).standardizedFileURL
        return git.lastPathComponent == gitName ? git.deletingLastPathComponent() : nil
    }

    /// The root, its `.git` and its `.claude` (when there) belong to the user.
    private static func isOwnedByUser(_ root: URL) -> Bool {
        [root, root.appending(path: gitName), root.appending(path: folderName)].allSatisfy { url in
            var info = stat()
            return lstat(path(url), &info) != 0 || info.st_uid == getuid()
        }
    }

    private static func text(of file: URL) -> String? {
        // `try?`: a git file that cannot be read means the local file stays with the starting folder.
        (try? String(contentsOf: file, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func path(_ url: URL) -> String {
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path(percentEncoded: false)
        return path.count > root.count && path.hasSuffix(root) ? String(path.dropLast()) : path
    }
}
