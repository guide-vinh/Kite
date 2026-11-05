import Foundation

/// A ⌘-clicked `file://` link inside a Kite terminal session's project, for the App to open in its editor (brief
/// T12w B2). Symlinks are already resolved and the file is inside `projectRoot`.
public struct TerminalEditorLink: Sendable, Equatable {
    /// The file (symlinks resolved).
    public let fileURL: URL
    /// The line (and column) from the link's URI fragment; `nil` when it names none.
    public let line: TerminalFileLine?
    /// The project root of the session the link was clicked in (`TerminalConfiguration.projectRoot`).
    public let projectRoot: URL

    public init(fileURL: URL, line: TerminalFileLine?, projectRoot: URL) {
        self.fileURL = fileURL
        self.line = line
        self.projectRoot = projectRoot
    }
}
