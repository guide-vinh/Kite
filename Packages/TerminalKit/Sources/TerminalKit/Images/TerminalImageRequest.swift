import Foundation

/// The user asked to see an image path printed in a terminal (G11, FR-TERM-100): a ⌘-click or the context menu's Open
/// Image (`view`), or its Quick Look (`quickLook`). The App shows it in its image viewer or the system's Quick Look
/// panel; nothing is ever opened automatically or launched.
public struct TerminalImageRequest: Sendable, Equatable {
    public enum Action: Sendable, Equatable {
        /// Kite's image viewer, beside the terminal.
        case view
        /// The system Quick Look panel.
        case quickLook
    }

    /// The file, symlinks resolved, when it exists; otherwise where the printed path points (the viewer says it is
    /// missing). Never logged.
    public let fileURL: URL
    /// Whether `fileURL` was an existing regular file when the click was resolved.
    public let fileExists: Bool
    /// The project root of the session the path was printed in (`TerminalConfiguration.projectRoot`).
    public let projectRoot: URL?
    /// The session the path was printed in: the App reads its output for the other images it printed.
    public let sessionID: UUID
    public let action: Action

    public init(fileURL: URL, fileExists: Bool, projectRoot: URL?, sessionID: UUID, action: Action) {
        self.fileURL = fileURL
        self.fileExists = fileExists
        self.projectRoot = projectRoot
        self.sessionID = sessionID
        self.action = action
    }
}
