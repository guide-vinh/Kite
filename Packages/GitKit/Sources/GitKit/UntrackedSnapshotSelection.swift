import CoreKit
import Foundation

/// Which untracked files a snapshot adds. Each file is `lstat`ed (its content is never read): regular files and
/// symlinks up to `maxFileBytes` are included, larger ones are skipped and reported; anything else (a vanished file,
/// a FIFO, an untracked nested repository listed as `name/`) is left out silently, since git would not record it as
/// a file either.
struct UntrackedSnapshotSelection: Sendable, Equatable {
    static let directorySuffix = UInt8(ascii: "/")
    static let pathSeparator = UInt8(ascii: "/")

    var included: [GitRepositoryPath] = []
    var skippedLargeFiles: [GitRepositoryPath] = []

    /// - Throws: `.snapshotTooLarge` when the included files exceed `maxUntrackedFiles` or `maxUntrackedBytes`.
    static func select(
        _ paths: [GitRepositoryPath],
        in root: URL,
        limits: GitSnapshotLimits
    ) throws(GitError) -> UntrackedSnapshotSelection {
        let rootBytes = root.withUnsafeFileSystemRepresentation { pointer in
            pointer.map { Array(String(cString: $0).utf8) } ?? []
        }
        var selection = UntrackedSnapshotSelection()
        var totalBytes: Int64 = 0
        for path in paths where path.bytes.last != directorySuffix {
            guard let size = fileSize(rootBytes + [pathSeparator] + path.bytes) else { continue }
            if size > limits.maxFileBytes {
                selection.skippedLargeFiles.append(path)
                continue
            }
            selection.included.append(path)
            totalBytes += size
        }
        let count = selection.included.count
        guard count <= limits.maxUntrackedFiles, totalBytes <= limits.maxUntrackedBytes else {
            throw .snapshotTooLarge(fileCount: count, totalBytes: totalBytes)
        }
        return selection
    }

    /// The `lstat` size of a regular file or symlink at the exact path bytes; `nil` for anything else or on failure.
    static func fileSize(_ pathBytes: [UInt8]) -> Int64? {
        var info = stat()
        let status = (pathBytes + [0]).withUnsafeBufferPointer { buffer in
            buffer.withMemoryRebound(to: CChar.self) { characters in
                characters.baseAddress.map { lstat($0, &info) } ?? -1
            }
        }
        let type = info.st_mode & S_IFMT
        guard status == 0, type == S_IFREG || type == S_IFLNK else { return nil }
        return Int64(info.st_size)
    }
}
