import CoreKit
import Darwin
import Foundation

/// Replaces an existing file atomically: writes a temp file in the same directory, copies the original's
/// permissions (and owner where allowed), then `rename(2)`s it over the target. The temp file never survives a
/// failure.
enum AtomicFileWriter {
    private static let tempNamePrefix = "."
    private static let tempNameInfix = ".kite-save-"
    private static let tempNameSuffix = ".tmp"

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
            let code = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            removeTemporaryFile(atPath: tempPath)
            throw TextFileErrorMapping.map(code, path: displayPath, fallback: TextFileError.writeFailed)
        }
        // Best effort: only root (or the owner, for a group it belongs to) may change ownership. A temp file
        // created by this user already has this user as owner, which is the common case.
        _ = chown(tempPath, original.ownerID, original.groupID)
        guard rename(tempPath, target.path(percentEncoded: false)) == 0 else {
            let code = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            removeTemporaryFile(atPath: tempPath)
            throw TextFileErrorMapping.map(code, path: displayPath, fallback: TextFileError.writeFailed)
        }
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
