import Foundation

/// `OpenedFileInspecting` backed by `FileManager`, off the main actor (`@concurrent`). The canonical form is the one
/// `FileManagerFolderValidator` gives project folders (standardized, symbolic links resolved), so containment in an
/// open project compares like with like.
struct FileManagerOpenedFileInspector: OpenedFileInspecting {
    /// The user's home folder (`FileManager.homeDirectoryForCurrentUser`; a temporary folder in tests).
    let homeDirectory: URL

    @concurrent
    func inspect(_ url: URL) async throws(FileOpenError) -> OpenedFile {
        guard url.isFileURL else {
            throw .notAFile(path: url.absoluteString)
        }
        let shown = url.path(percentEncoded: false)
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
            throw .notFound(path: shown)
        }
        guard !isDirectory.boolValue else {
            throw .notAFile(path: shown)
        }
        guard FileManager.default.isReadableFile(atPath: path) else {
            throw .unreadable(path: shown)
        }
        let file = URL(filePath: path, directoryHint: .notDirectory)
        let folderPath = file.deletingLastPathComponent().path(percentEncoded: false)
        let folder = URL(filePath: folderPath, directoryHint: .isDirectory)
        let home = homeDirectory.standardizedFileURL.resolvingSymlinksInPath()
        return OpenedFile(
            url: file,
            folder: folder,
            isFolderTooBroad: ProjectFolderBreadth.isTooBroad(folder, home: home, isVolume: Self.isVolume(folder))
        )
    }

    private static func isVolume(_ folder: URL) -> Bool {
        do {
            return try folder.resourceValues(forKeys: [.isVolumeKey]).isVolume ?? false
        } catch {
            // The folder exists (its file was just read); a failed read counts as not a volume root, so the open goes
            // on and folder validation reports any real problem.
            return false
        }
    }
}
