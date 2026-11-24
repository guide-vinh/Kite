import CoreKit
import Foundation
import os

/// A private, uniquely named folder (owner-only permissions) that holds one snapshot's temporary index. Created per
/// snapshot and removed right after it.
struct SnapshotIndexFolder: Sendable {
    static let namePrefix = "KiteGitSnapshot-"
    static let indexFileName = "index"
    /// Owner read, write and search only.
    static let permissions = 0o700

    let url: URL

    var indexFile: URL {
        url.appending(path: Self.indexFileName, directoryHint: .notDirectory)
    }

    /// - Throws: `.snapshotStorageFailed` when the folder cannot be created.
    static func create(in base: URL) throws(GitError) -> SnapshotIndexFolder {
        let url = base.appending(path: namePrefix + UUID().uuidString, directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(
                at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: permissions]
            )
        } catch {
            throw .snapshotStorageFailed
        }
        return SnapshotIndexFolder(url: url)
    }

    /// Copies the user's index (only read) into the folder, so `git add` reuses its stat cache.
    /// - Throws: `.snapshotStorageFailed` when the copy fails.
    func seed(from userIndex: URL) throws(GitError) {
        do {
            try FileManager.default.copyItem(at: userIndex, to: indexFile)
        } catch {
            throw .snapshotStorageFailed
        }
    }

    /// Removes the folder; a failure is logged (without the path), never thrown: the snapshot itself succeeded or
    /// already failed for its own reason, and the OS purges its temporary folder eventually.
    func remove(logger: Logger) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            logger.error("snapshot index folder could not be removed")
        }
    }
}
