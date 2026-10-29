import Foundation

/// Shared check used by the shell resolver and the executable locator.
enum ExecutableFileCheck {
    /// `true` when `path` exists, is not a directory and is executable by the current user.
    static func isExecutableFile(atPath path: String) -> Bool {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return false
        }
        return fileManager.isExecutableFile(atPath: path)
    }
}
