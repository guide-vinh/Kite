import CoreKit
import Foundation

/// What the project rail reads from the open projects (implemented by `WorkspaceRegistry`; a fake in tests). Reads are
/// observation-tracked when the implementation is `@Observable`, so the rail follows opens, closes, reorders and git
/// status changes without polling them.
@MainActor
protocol ProjectRailSource: AnyObject {
    /// The canonical URLs of the open projects, in rail order.
    var openProjectURLs: [URL] { get }
    /// The git part of the project's tile (from its git panel state); `nil` for a URL that is not open.
    func railSnapshot(for url: URL) -> ProjectRailSnapshot?
    /// What each of the project's running terminal sessions has in the foreground (probed off the main actor).
    func terminalActivities(for url: URL) async -> [TerminalForegroundActivity]
    /// Moves the project `offset` places in the rail order and persists the order; out of range does nothing.
    func moveProject(_ url: URL, by offset: Int)
}
