import CoreKit
import Foundation

/// A terminal tab the user closed, as Reopen Closed Tab brings it back (REOPENTAB): a fresh shell in its last known
/// folder with its custom name, in the panel or the editor strip where it was. Never a command run again, never an AI
/// session resumed. Its output is kept in memory only (FR-TERM-25 keeps no file for a closed tab), capped by
/// `Limits.maxRestoredScrollbackLines` / `maxRestoredScrollbackBytes`, and only while Restore terminal output is on.
struct ClosedTerminalTab: Sendable {
    let folder: URL?
    let customName: String?
    /// Its position in the terminals' order (`TerminalTabsViewModel.tabs`) when it closed.
    let index: Int
    /// Its place in the editor area; `nil` in the panel. Set by the workspace, which knows the editor strip.
    var editorPlace: EditorStripPlace?
    /// The output read as it closed; `nil` when Restore terminal output is off.
    let output: Task<String, Never>?
    let closedAt: Date
}
