import CoreKit
import Foundation

/// Depth-first walk of a project folder with `FileManager`, shared by the file index and Find in Files.
///
/// `.git` is never entered or reported. Symbolic links are reported but never followed (no loops, nothing outside the
/// project). Unreadable subfolders are skipped (counted in `skippedDirectories`); only the start folder throws.
/// Cancellation is checked before every folder.
struct ProjectTreeWalker {
    struct Item {
        let url: URL
        let relativePath: String
        /// For a symbolic link: whether its target is a folder.
        let isDirectory: Bool
        let isSymbolicLink: Bool
    }

    private static let resourceKeys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isHiddenKey]

    let includeHidden: Bool
    private(set) var skippedDirectories = 0

    /// Calls `visit` for every item below `directory` (whose path relative to the root is `relativePath`, `""` for
    /// the root). `visit` returns `false` to stop the walk.
    mutating func walk(
        _ directory: URL,
        relativePath: String,
        visit: (Item) throws(SearchError) -> Bool
    ) throws(SearchError) {
        var pending: [(URL, String)] = []
        guard try enqueueChildren(
            of: directory,
            relativePath: relativePath,
            isStart: true,
            into: &pending,
            visit: visit
        )
        else { return }
        while let (folder, folderPath) = pending.popLast() {
            if try !enqueueChildren(
                of: folder,
                relativePath: folderPath,
                isStart: false,
                into: &pending,
                visit: visit
            ) {
                return
            }
        }
    }

    /// Lists one folder, visits its items and queues its subfolders. Returns `false` when `visit` asked to stop.
    private mutating func enqueueChildren(
        of folder: URL,
        relativePath: String,
        isStart: Bool,
        into pending: inout [(URL, String)],
        visit: (Item) throws(SearchError) -> Bool
    ) throws(SearchError) -> Bool {
        guard !Task.isCancelled else { throw .cancelled }
        guard let children = try contents(of: folder, isStart: isStart) else { return true }
        for child in children {
            guard let item = item(for: child, parentPath: relativePath) else { continue }
            guard try visit(item) else { return false }
            if item.isDirectory, !item.isSymbolicLink {
                pending.append((child, item.relativePath))
            }
        }
        return true
    }

    private mutating func contents(of folder: URL, isStart: Bool) throws(SearchError) -> [URL]? {
        do {
            return try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: Self.resourceKeys, options: []
            )
        } catch {
            if isStart {
                throw .fileSystem(FileSystemErrorMapping.map(error, url: folder))
            }
            skippedDirectories += 1
            return nil
        }
    }

    private func item(for url: URL, parentPath: String) -> Item? {
        let name = url.lastPathComponent
        guard name != ProjectPathRules.gitDirectoryName else { return nil }
        // An entry that vanished between listing and reading its attributes is skipped; the watcher reports it.
        guard let values = try? url.resourceValues(forKeys: Set(Self.resourceKeys)) else { return nil }
        if !includeHidden, name.hasPrefix(ProjectPathRules.hiddenPrefix) || values.isHidden == true {
            return nil
        }
        let isLink = values.isSymbolicLink == true
        let isDirectory = isLink ? Self.linkTargetIsDirectory(url) : values.isDirectory == true
        let path = parentPath.isEmpty ? name : parentPath + String(ProjectPathRules.separator) + name
        return Item(url: url, relativePath: path, isDirectory: isDirectory, isSymbolicLink: isLink)
    }

    /// Resolves the link once. A broken or looping link is not a folder.
    private static func linkTargetIsDirectory(_ link: URL) -> Bool {
        let target = link.resolvingSymlinksInPath()
        // `try?`: an unreadable target is treated like a broken link (a file entry).
        return (try? target.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }
}
