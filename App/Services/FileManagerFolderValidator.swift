import Foundation

/// `FolderValidating` backed by `FileManager`. All disk access runs off the main actor (`@concurrent`).
struct FileManagerFolderValidator: FolderValidating {
    @concurrent
    func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL {
        let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
        let path = canonical.path(percentEncoded: false)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
            throw .notFound(path: url.path(percentEncoded: false))
        }
        guard isDirectory.boolValue else {
            throw .notADirectory(path: url.path(percentEncoded: false))
        }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    @concurrent
    func isExistingDirectory(_ url: URL) async -> Bool {
        var isDirectory: ObjCBool = false
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }
}
