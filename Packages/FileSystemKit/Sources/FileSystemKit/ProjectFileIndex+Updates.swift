import CoreKit
import Foundation

/// Incremental updates from file system events.
extension ProjectFileIndex {
    /// One changed folder: its path relative to the root, whether it still exists, and its new subtree.
    private struct SubtreeUpdate {
        let relativePath: String
        let exists: Bool
        let entries: [IndexedEntry]
    }

    public func apply(_ event: FileChangeEvent) async throws(SearchError) {
        guard let root, let enumerator = activeEnumerator else { return }
        let paths = changedPaths(event, root: root)
        if event.requiresRescan || paths.contains("") {
            try await rebuild(root: root, options: options)
            return
        }
        let started = generation
        var updates: [SubtreeUpdate] = []
        for path in paths {
            try await updates.append(subtree(path, root: root, enumerator: enumerator))
        }
        guard started == generation else { return }
        for update in updates {
            replace(update)
        }
        corpus = FuzzyCorpus(candidates)
        let total = candidates.count
        logger.info("Index updated: \(updates.count) folders, \(total) entries")
    }

    /// Relative paths of the changed folders inside the root that the index can contain, without folders whose
    /// ancestor is also listed (its subtree covers them). `""` stands for the root itself.
    private func changedPaths(_ event: FileChangeEvent, root: URL) -> [String] {
        let all = event.directories.compactMap { ProjectPathRules.relativePath(of: $0, root: root) }
            .filter { !ProjectPathRules.isInGitDirectory($0) }
            .filter { options.includeHidden || !ProjectPathRules.isHidden($0) }
            .sorted()
        var result: [String] = []
        for path in all {
            let isCovered = result.contains { $0.isEmpty || path == $0 || path.hasPrefix($0 + "/") }
            if !isCovered {
                result.append(path)
            }
        }
        return result
    }

    private func subtree(
        _ path: String,
        root: URL,
        enumerator: any ProjectFileEnumerating
    ) async throws(SearchError) -> SubtreeUpdate {
        let folder = root.appending(path: path, directoryHint: .isDirectory)
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(
            atPath: folder.path(percentEncoded: false),
            isDirectory: &isDirectory
        )
        guard exists, isDirectory.boolValue else {
            return SubtreeUpdate(relativePath: path, exists: false, entries: [])
        }
        do {
            let entries = try await enumerator.entries(under: folder, root: root, options: options)
            return SubtreeUpdate(relativePath: path, exists: true, entries: entries)
        } catch .fileSystem(.notFound) {
            // Removed while being enumerated: same as gone.
            return SubtreeUpdate(relativePath: path, exists: false, entries: [])
        }
    }

    /// Drops everything below the folder (and the folder itself when it is gone), then adds the new subtree. A folder
    /// that is new to the index is added too, unless the git source lists nothing in it (git has no empty folders).
    private func replace(_ update: SubtreeUpdate) {
        let path = update.relativePath
        let prefix = path + "/"
        var wasIndexed = false
        candidates.removeAll { candidate in
            let entryPath = candidate.entry.relativePath
            if entryPath == path {
                wasIndexed = true
                return !update.exists
            }
            return entryPath.hasPrefix(prefix)
        }
        if update.exists, !wasIndexed, !usesGitSource || !update.entries.isEmpty {
            candidates.append(FuzzyCandidate(entry: IndexedEntry(relativePath: path, isDirectory: true)))
        }
        candidates.append(contentsOf: update.entries.map(FuzzyCandidate.init(entry:)))
    }
}
