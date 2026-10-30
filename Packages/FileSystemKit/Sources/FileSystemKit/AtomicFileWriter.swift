import CoreKit
import Darwin
import Foundation

/// Replaces an existing file atomically: writes a temp file in the same directory, copies the original's
/// permissions (and owner where allowed), extended attributes and ACL, then `rename(2)`s it over the target. The temp
/// file never survives a failure.
///
/// Metadata policy: a failure to copy the extended attributes or the ACL fails the save (typed `TextFileError`, the
/// original file untouched) rather than silently dropping them, e.g. a quarantine flag, Finder tags or an access
/// list. Both live on the same volume as the original, so the copy fails only on a real error.
enum AtomicFileWriter {
    private static let tempNamePrefix = "."
    private static let tempNameInfix = ".kite-save-"
    private static let tempNameSuffix = ".tmp"
    /// What `copyfile(3)` copies from the original onto the temp file: extended attributes and the ACL only (the
    /// permission bits and owner are set explicitly above it; the data is the new content).
    private static let metadataFlags = copyfile_flags_t(COPYFILE_XATTR | COPYFILE_ACL)

    /// - Parameters:
    ///   - target: the real file (symlinks already resolved); must exist.
    ///   - original: its current status, whose permissions and owner are kept.
    ///   - displayPath: the path used in errors.
    static func write(
        _ data: Data,
        replacing target: URL,
        original: FileStatus,
        displayPath: String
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
        guard copyfile(targetPath, tempPath, nil, metadataFlags) == 0, rename(tempPath, targetPath) == 0 else {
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
