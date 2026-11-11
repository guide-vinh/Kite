import Foundation

/// One remembered terminal tab (`TerminalTabsRecord`): the name the user gave it and the folder its shell was in.
/// Never a command, a title or scrollback: a restored tab is a fresh shell (FR-TERM-18).
struct TerminalTabRecord: Codable, Sendable, Equatable {
    /// `TerminalTab.customName` (Rename Tab, FR-TERM-17); `nil`: the automatic title.
    let customName: String?
    /// The shell's last known folder, inside or outside the project; `nil`: the project root.
    let folder: URL?
}
