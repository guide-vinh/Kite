import CoreKit
import Foundation

/// The coordinator ("Agent tổng", step 52): one Claude Code session in the hub folder that coordinates the Supervisor
/// session of every project on the rail. Pure (`CoordinatorHubTests`).
enum CoordinatorHub {
    /// The coordinator's session name: the one place it is defined (the hub template's README names it too).
    static let sessionName = "agent-tong"
    /// The file whose absence means the hub folder is not set up yet.
    static let instructionsFileName = "CLAUDE.md"
    private static let pathSeparator = "/"

    /// `claude --name agent-tong --add-dir <project> …`: every open project (rail order) except the hub itself.
    static func line(hub: URL, openProjects: [URL]) -> String {
        let hubPath = comparablePath(hub)
        let others = openProjects.filter { comparablePath($0) != hubPath }
        return ClaudeLaunchLine.line(name: sessionName, additionalDirectories: others)
    }

    /// The standardized path without a trailing `/`, so `/a/hub` and `/a/hub/` are the same folder.
    private static func comparablePath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        return path != pathSeparator && path.hasSuffix(pathSeparator) ? String(path.dropLast()) : path
    }
}
