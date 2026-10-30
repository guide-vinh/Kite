import CoreKit
import Darwin
import Foundation

/// The `stat(2)` fields the text file service needs. Symlinks are followed.
struct FileStatus {
    /// Permission bits of `st_mode` (rwx for user/group/other plus setuid, setgid and sticky).
    private static let permissionMask: mode_t = S_IRWXU | S_IRWXG | S_IRWXO | S_ISUID | S_ISGID | S_ISVTX
    private static let nanosecondsPerSecond: Double = 1_000_000_000

    let size: Int64
    let isDirectory: Bool
    let permissions: mode_t
    let ownerID: uid_t
    let groupID: gid_t
    let fingerprint: FileFingerprint

    /// Reads the status of `path`; throws the `errno` of a failed `stat`.
    static func read(atPath path: String) throws(POSIXError) -> FileStatus {
        var info = stat()
        guard stat(path, &info) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        let seconds = Double(info.st_mtimespec.tv_sec) + Double(info.st_mtimespec.tv_nsec) / nanosecondsPerSecond
        return FileStatus(
            size: Int64(info.st_size),
            isDirectory: info.st_mode & S_IFMT == S_IFDIR,
            permissions: info.st_mode & permissionMask,
            ownerID: info.st_uid,
            groupID: info.st_gid,
            fingerprint: FileFingerprint(
                modificationDate: Date(timeIntervalSince1970: seconds),
                size: Int64(info.st_size),
                fileIdentifier: UInt64(info.st_ino)
            )
        )
    }
}
