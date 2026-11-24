import CoreKit
import Foundation

/// Which untracked files a snapshot adds. Each file is `lstat`ed (its content is never read): regular files and
/// symlinks up to `maxFileBytes` are included. Every other listed path is recorded in `excluded` with its reason: a
/// larger file, an untracked nested repository (listed as `name/`), a FIFO, socket or device, a file that vanished
/// since the listing, or one whose `lstat` failed otherwise. Nothing is left out silently.
struct UntrackedSnapshotSelection: Sendable, Equatable {
    static let directorySuffix = UInt8(ascii: "/")
    static let pathSeparator = UInt8(ascii: "/")

    var included: [GitRepositoryPath] = []
    var excluded: [GitSnapshotExclusion] = []

    /// What `lstat` says of one listed path.
    enum Probe: Equatable {
        /// A regular file or symlink of this size.
        case file(Int64)
        case excluded(GitSnapshotExclusionReason)
    }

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
        for path in paths {
            switch probe(path, rootBytes: rootBytes, maxFileBytes: limits.maxFileBytes) {
            case let .file(size):
                selection.included.append(path)
                totalBytes += size
            case let .excluded(reason):
                selection.excluded.append(GitSnapshotExclusion(path: path, reason: reason))
            }
        }
        let count = selection.included.count
        guard count <= limits.maxUntrackedFiles, totalBytes <= limits.maxUntrackedBytes else {
            throw .snapshotTooLarge(fileCount: count, totalBytes: totalBytes)
        }
        return selection
    }

    /// A `name/` entry is a nested repository (without `--directory`, git lists no other folder); anything else is
    /// `lstat`ed, and a file over `maxFileBytes` is too large.
    static func probe(_ path: GitRepositoryPath, rootBytes: [UInt8], maxFileBytes: Int64) -> Probe {
        if path.bytes.last == directorySuffix {
            return .excluded(.nestedRepository)
        }
        let probe = lstatProbe(rootBytes + [pathSeparator] + path.bytes)
        if case let .file(size) = probe, size > maxFileBytes {
            return .excluded(.tooLarge(bytes: size))
        }
        return probe
    }

    /// The `lstat` of the exact path bytes: a regular file or symlink's size, else why it is left out.
    static func lstatProbe(_ pathBytes: [UInt8]) -> Probe {
        var info = stat()
        var failure: Int32 = 0
        let status = (pathBytes + [0]).withUnsafeBufferPointer { buffer in
            buffer.withMemoryRebound(to: CChar.self) { characters in
                let status = characters.baseAddress.map { lstat($0, &info) } ?? -1
                failure = errno
                return status
            }
        }
        guard status == 0 else {
            return .excluded(failure == ENOENT || failure == ENOTDIR ? .vanished : .unreadable)
        }
        let type = info.st_mode & S_IFMT
        guard type == S_IFREG || type == S_IFLNK else {
            return .excluded(.notARegularFile)
        }
        return .file(Int64(info.st_size))
    }
}
