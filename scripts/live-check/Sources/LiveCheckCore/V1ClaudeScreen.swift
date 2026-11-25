import Foundation

/// What the copy's terminal shows after `claude` was typed (V1.claude), read from its Accessibility text.
public enum V1ClaudeScreen: Sendable, Equatable {
    /// The shell could not start it ("command not found" and the like).
    case notFound
    /// Claude Code's folder-trust question (answered with Escape: exit, never a prompt).
    case trustQuestion
    /// Claude Code's main interface.
    case interface
    /// Nothing recognisable yet.
    case unknown

    static let notFoundMarkers = [
        "command not found: claude",
        "claude: command not found",
        "no such file or directory: claude",
    ]
    static let trustMarkers = ["trust the files in this folder", "trust this folder", "Do you trust"]
    static let interfaceMarkers = ["Claude Code", "Welcome to Claude", "? for shortcuts", "for shortcuts"]

    public static func classify(_ text: String) -> V1ClaudeScreen {
        let lowered = text.lowercased()
        if notFoundMarkers.contains(where: { lowered.contains($0.lowercased()) }) {
            return .notFound
        }
        if trustMarkers.contains(where: { lowered.contains($0.lowercased()) }) {
            return .trustQuestion
        }
        if interfaceMarkers.contains(where: { lowered.contains($0.lowercased()) }) {
            return .interface
        }
        return .unknown
    }

    /// The trust question and the main interface both are Claude Code's interface.
    public var isClaudeInterface: Bool {
        self == .trustQuestion || self == .interface
    }
}
