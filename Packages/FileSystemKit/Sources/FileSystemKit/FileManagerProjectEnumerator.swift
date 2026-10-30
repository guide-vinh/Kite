import CoreKit
import Foundation
import os

/// `ProjectFileEnumerating` by walking the folder with `FileManager` (no git, nothing ignored except `.git`).
/// Hidden means a name starting with `.` or the hidden file flag, like the file tree.
public struct FileManagerProjectEnumerator: ProjectFileEnumerating {
    private let logger: Logger

    public init(loggerFactory: LoggerFactory) {
        logger = loggerFactory.logger(for: .fileSystemKit)
    }

    @concurrent
    public func entries(
        under directory: URL,
        root: URL,
        options: FileIndexOptions
    ) async throws(SearchError) -> [IndexedEntry] {
        guard let prefix = ProjectPathRules.relativePath(of: directory, root: root) else {
            throw .fileSystem(.outsideProject(directory))
        }
        var walker = ProjectTreeWalker(includeHidden: options.includeHidden)
        var entries: [IndexedEntry] = []
        try walker.walk(directory, relativePath: prefix) { item in
            entries.append(IndexedEntry(relativePath: item.relativePath, isDirectory: item.isDirectory))
            return true
        }
        if walker.skippedDirectories > 0 {
            logger.info("Index walk skipped \(walker.skippedDirectories) unreadable folders")
        }
        return entries
    }
}
