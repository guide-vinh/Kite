import CoreKit
import Foundation

/// Whether a file system event can change a diff: git metadata (the index, HEAD), a rescan, or the file's own folder.
enum DiffRefreshFilter {
    static func isRelevant(_ event: FileChangeEvent, to file: URL) -> Bool {
        if event.gitMetadataChanged || event.requiresRescan {
            return true
        }
        let folder = file.deletingLastPathComponent().standardizedFileURL.path
        return event.directories.contains { directory in
            directory.standardizedFileURL.path == folder
        }
    }
}
