import Foundation

/// `CoordinatorHubFolderInspecting` on disk, off the main actor: three existence checks, nothing read or written.
/// A marker or `CLAUDE.md` counts only as a file (a folder of that name does not).
struct FileManagerCoordinatorHubFolderInspector: CoordinatorHubFolderInspecting {
    @concurrent
    func state(of folder: URL) async -> CoordinatorHubFolderState {
        let marker = folder.appending(path: CoordinatorHubFolderState.markerPath, directoryHint: .notDirectory)
        let instructions = folder.appending(path: CoordinatorHub.instructionsFileName, directoryHint: .notDirectory)
        return CoordinatorHubFolderState(
            .init(
                isFolder: Self.exists(folder, asFolder: true),
                hasHubMarker: Self.exists(marker, asFolder: false),
                hasInstructions: Self.exists(instructions, asFolder: false)
            )
        )
    }

    private static func exists(_ url: URL, asFolder: Bool) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory)
        return exists && isDirectory.boolValue == asFolder
    }
}
