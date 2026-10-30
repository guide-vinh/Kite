import CoreKit
import Darwin
import Foundation
import os

/// Replaces an existing file atomically: writes a temp file in the same directory, copies the original's
/// permissions (and owner where allowed), extended attributes and ACL, then `rename(2)`s it over the target. The temp
/// file never survives a failure.
///
/// Metadata policy: the extended attributes and the ACL are copied with `copyfile(3)` before the `rename(2)`.
/// - The volume does not support them (`ENOTSUP`/`EOPNOTSUPP`, e.g. exFAT, FAT, some SMB shares): the save continues.
///   Such a volume could not have held them, so nothing is lost; this is logged at `.debug` without the path.
/// - Any other copy error fails the save (typed `TextFileError`, the original file untouched) rather than silently
///   dropping them, e.g. a quarantine flag, Finder tags or an access list.
enum AtomicFileWriter {
    private static let tempNamePrefix = "."
    private static let tempNameInfix = ".kite-save-"
    private static let tempNameSuffix = ".tmp"
    /// `copyfile(3)` errors meaning the volume cannot store extended attributes or ACLs at all.
    private static let unsupportedMetadataErrors: Set<Int32> = [ENOTSUP, EOPNOTSUPP]

    /// - Parameters:
    ///   - target: the real file (symlinks already resolved); must exist.
    ///   - original: its current status, whose permissions and owner are kept.
    ///   - displayPath: the path used in errors.
    ///   - copyMetadata: copies the original's extended attributes and ACL onto the temp file.
    ///   - logger: FileSystemKit's logger (paths are never logged here).
    static func write(
        _ data: Data,
        replacing target: URL,
        original: FileStatus,
        displayPath: String,
        copyMetadata: FileManagerTextFileService.MetadataCopier,
        logger: Logger
    ) throws(TextFileError) {
        let tempURL = temporaryURL(next: target)
        let tempPath = tempURL.path(percentEncoded: false)
        do {
            try data.write(to: tempURL, options: .withoutOverwriting)
        } catch {
            removeTemporaryFile(atPath: tempPath)
            throw TextFileErrorMapping.map(error, path: displayPath, fallback: TextFileError.writeFailed)
        }
        guard chmod(tempPath, original.permissions) == 0 else {
            throw failure(errno, removing: tempPath, displayPath: displayPath)
        }
        // Best effort: only root (or the owner, for a group it belongs to) may change ownership. A temp file
        // created by this user already has this user as owner, which is the common case.
        _ = chown(tempPath, original.ownerID, original.groupID)
        let targetPath = target.path(percentEncoded: false)
        let copyError = copyMetadata(targetPath, tempPath)
        if unsupportedMetadataErrors.contains(copyError) {
            logger.debug("Volume does not support extended attributes or ACLs (errno \(copyError)); saving without")
        } else if copyError != 0 {
            throw failure(copyError, removing: tempPath, displayPath: displayPath)
        }
        guard rename(tempPath, targetPath) == 0 else {
            throw failure(errno, removing: tempPath, displayPath: displayPath)
        }
    }

    /// Removes the temp file and maps the failed call's `errno` to the typed error.
    private static func failure(_ code: Int32, removing tempPath: String, displayPath: String) -> TextFileError {
        let error = POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        removeTemporaryFile(atPath: tempPath)
        return TextFileErrorMapping.map(error, path: displayPath, fallback: TextFileError.writeFailed)
    }

    private static func temporaryURL(next target: URL) -> URL {
        let name = tempNamePrefix + target.lastPathComponent + tempNameInfix + UUID().uuidString + tempNameSuffix
        return target.deletingLastPathComponent().appending(path: name, directoryHint: .notDirectory)
    }

    private static func removeTemporaryFile(atPath path: String) {
        // `unlink` fails harmlessly with ENOENT when the temp file was never created; there is nothing else to do.
        _ = unlink(path)
    }
}
