import CoreKit
import Foundation

/// The coordinator ("Agent tổng", step 52): one Claude Code session in the hub folder that coordinates the Supervisor
/// session of every project on the rail. Pure (`CoordinatorHubTests`).
enum CoordinatorHub {
    /// The coordinator's session name: the one place it is defined (the hub template's README names it too).
    static let sessionName = "agent-tong"
    /// The file whose absence means the hub folder is not set up yet.
    static let instructionsFileName = "CLAUDE.md"
    /// The default hub folder's name in the user's Documents folder (S53); `Kite Hub 2`, `Kite Hub 3` … when a project
    /// already has the name (`CoordinatorDefaultHubLocator`). A folder name, not UI text, so never localized.
    static let defaultFolderName = "Kite Hub"
    private static let pathSeparator = "/"

    /// `claude --name agent-tong --add-dir <project> …`: every open project (rail order) except the hub itself.
    static func line(hub: URL, openProjects: [URL]) -> String {
        let hubPath = comparablePath(hub)
        let others = openProjects.filter { comparablePath($0) != hubPath }
        return ClaudeLaunchLine.line(name: sessionName, additionalDirectories: others)
    }

    /// Where the hub folder picker opens: the folder holding the current project, so the project itself is not the
    /// obvious pick (a hub usually sits beside the projects); `nil` without a current project.
    static func pickerStartingDirectory(currentProject: URL?) -> URL? {
        currentProject?.standardizedFileURL.deletingLastPathComponent()
    }

    /// The default hub folders to try in `documents`, in order: `Kite Hub`, `Kite Hub 2` … (S53).
    static func defaultFolderCandidates(in documents: URL) -> [URL] {
        (1 ... Limits.coordinatorDefaultHubFolders).map { number in
            let name = number == 1 ? defaultFolderName : "\(defaultFolderName) \(number)"
            return documents.appending(path: name, directoryHint: .isDirectory)
        }
    }

    /// Whether both are the same folder: a trailing `/` and the Unicode form of the name do not matter. The caller
    /// resolves symlinks first (`CoordinatorFolderResolver`).
    static func isSameFolder(_ lhs: URL, _ rhs: URL) -> Bool {
        comparablePath(lhs) == comparablePath(rhs)
    }

    /// The standardized path without a trailing `/`, so `/a/hub` and `/a/hub/` are the same folder.
    private static func comparablePath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        return path != pathSeparator && path.hasSuffix(pathSeparator) ? String(path.dropLast()) : path
    }
}
