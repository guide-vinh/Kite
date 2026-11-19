import Foundation

/// One remembered terminal tab (`TerminalTabsRecord`): the name the user gave it, the folder its shell was in, when its
/// output was saved (FR-TERM-25) the id of that file, and the Claude Code session name Kite started in it (step 52).
/// Never a command or a title: a restored tab is a fresh shell (FR-TERM-18).
struct TerminalTabRecord: Codable, Sendable, Equatable {
    /// `TerminalTab.customName` (Rename Tab, FR-TERM-17); `nil`: the automatic title.
    let customName: String?
    /// The shell's last known folder, inside or outside the project; `nil`: the project root.
    let folder: URL?
    /// The saved output's file (`TerminalScrollbackStoring`), since record version 2; `nil`: none (and in every
    /// version 1 record, which has no such field).
    let scrollbackID: UUID?
    /// `TerminalTab.claudeSessionName` (a project's Supervisor, or the coordinator), since record version 3, so a
    /// restored hub tab is found again and Supervisor numbering goes on; `nil`: none (and in every older record).
    let claudeSessionName: String?

    init(customName: String?, folder: URL?, scrollbackID: UUID? = nil, claudeSessionName: String? = nil) {
        self.customName = customName
        self.folder = folder
        self.scrollbackID = scrollbackID
        self.claudeSessionName = claudeSessionName
    }
}
