import Foundation

/// Tells whether a folder inside a repository is the root of a repository of its own (a submodule, a linked worktree,
/// a clone in a subfolder), as git decides it: by its `.git` entry. No process is run.
enum NestedRepository {
    static let gitEntryName = ".git"
    /// Every git folder has it, a linked worktree's and a submodule's included.
    static let headName = "HEAD"
    /// What a `.git` FILE holds: this, then the git folder's path (relative to the file's folder, or absolute).
    static let gitFilePrefix = "gitdir: "
    static let pathSeparator = "/"

    /// `false` for a `.git` that leads to no git folder (a copied submodule, a removed worktree): git finds no
    /// repository there either.
    static func isRoot(_ folder: URL) -> Bool {
        let entry = folder.appending(path: gitEntryName, directoryHint: .notDirectory)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: entry.path(percentEncoded: false), isDirectory: &isDirectory),
              let gitFolder = isDirectory.boolValue ? entry : target(ofGitFile: entry, in: folder)
        else { return false }
        let head = gitFolder.appending(path: headName, directoryHint: .notDirectory)
        // A HEAD that is a symbolic link to an unborn branch does not "exist"; its own attributes can be read.
        // `try?`: no HEAD that can be read means no repository.
        return (try? FileManager.default.attributesOfItem(atPath: head.path(percentEncoded: false))) != nil
    }

    private static func target(ofGitFile file: URL, in folder: URL) -> URL? {
        // `try?`: a `.git` file that cannot be read leads to no repository.
        guard (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true,
              let text = try? String(contentsOf: file, encoding: .utf8), text.hasPrefix(gitFilePrefix)
        else { return nil }
        let path = text.dropFirst(gitFilePrefix.count).trimmingCharacters(in: .newlines)
        guard !path.isEmpty else { return nil }
        return path.hasPrefix(pathSeparator)
            ? URL(filePath: path, directoryHint: .isDirectory)
            : folder.appending(path: path, directoryHint: .isDirectory)
    }
}
