import Foundation

/// Whether a folder is too broad to open as a project for a single file (FR-PRJ-11, Supervisor decision): the user's
/// home folder, a volume root or `/`. Pure: the caller resolves the paths and reads `isVolume` from the disk.
enum ProjectFolderBreadth {
    private static let fileSystemRoot = DirectoryKey(URL(filePath: "/", directoryHint: .isDirectory))

    static func isTooBroad(_ folder: URL, home: URL, isVolume: Bool) -> Bool {
        let key = DirectoryKey(folder)
        return isVolume || key == fileSystemRoot || key == DirectoryKey(home)
    }
}
