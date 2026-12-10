import Foundation

/// A terminal tab whose foreground process is something other than its idle shell, as listed in the
/// "terminate running processes?" question.
struct TerminalBusyTab: Sendable, Equatable {
    let tabID: UUID
    /// The tab's title when it was probed.
    let title: String
    /// The foreground processes' names (unique, in pid order); empty when none could be read.
    let processNames: [String]
    /// Whether one of them is the Claude Code CLI by its executable path (`TerminalForegroundActivity.running`); read
    /// by the project rail only, not shown in the question.
    let includesClaude: Bool
    /// Whether one of them is the Codex CLI the same way (step 50 A2); read by the project rail and the pills only.
    let includesCodex: Bool
    /// The project of the tab's window; set only for the quit question, which lists every window's tabs.
    var projectName: String?

    init(
        tabID: UUID,
        title: String,
        processNames: [String],
        includesClaude: Bool = false,
        includesCodex: Bool = false,
        projectName: String? = nil
    ) {
        self.tabID = tabID
        self.title = title
        self.processNames = processNames
        self.includesClaude = includesClaude
        self.includesCodex = includesCodex
        self.projectName = projectName
    }

    /// The same tab, labeled with its window's project.
    func inProject(_ name: String) -> Self {
        var copy = self
        copy.projectName = name
        return copy
    }
}
