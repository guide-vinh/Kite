import CoreKit
import Foundation

/// Renames one item in place without ever replacing another item.
///
/// `renamex_np(…, RENAME_EXCL)` fails atomically when the destination exists. The one allowed exception is a
/// case-only rename on a case-insensitive volume (`a.txt` → `A.txt`): the "existing" destination is the item itself
/// (same `fileResourceIdentifier`), so a plain `rename(2)` changes the name's case. `rename(2)` and `renamex_np`
/// act on a symlink itself, never on its target.
enum ItemRenamer {
    static func rename(_ source: URL, to target: URL) throws(FileSystemError) {
        let sourcePath = source.path(percentEncoded: false)
        let targetPath = target.path(percentEncoded: false)
        if renamex_np(sourcePath, targetPath, UInt32(RENAME_EXCL)) == 0 {
            return
        }
        let code = errno
        guard code == EEXIST, isSameItem(source, target) else {
            throw FileSystemErrorMapping.mapOperation(errno: code, url: code == EEXIST ? target : source)
        }
        guard Darwin.rename(sourcePath, targetPath) == 0 else {
            throw FileSystemErrorMapping.mapOperation(errno: errno, url: source)
        }
    }

    /// Whether both URLs name the same file system object (the item's own entry; symlinks are not followed).
    static func isSameItem(_ lhs: URL, _ rhs: URL) -> Bool {
        guard let left = identifier(of: lhs), let right = identifier(of: rhs) else {
            return false
        }
        return left.isEqual(right)
    }

    private static func identifier(of url: URL) -> NSObject? {
        // A fresh URL so no cached resource value is used.
        let fresh = URL(filePath: url.path(percentEncoded: false))
        do {
            let values = try fresh.resourceValues(forKeys: [.fileResourceIdentifierKey])
            return values.fileResourceIdentifier as? NSObject
        } catch {
            return nil // Unreadable or missing: not provably the same item, so the rename reports `.nameTaken`.
        }
    }
}
