/// Whether a tab's Chat toggle (tab bar button, A's control, ⌃⌘C, the menu item) acts (CHATVIEW, design §2): only on
/// a tab running local Claude Code, or to close a Chat that is open (its agent may have ended since). Pure.
enum ChatToggleAvailability: Equatable {
    /// The toggle acts.
    case available
    /// No tab is selected (no terminal tab at all).
    case noTab
    /// The tab runs no local Claude Code: a shell, Codex, ssh or a container ("Chat works with Claude Code running in
    /// this tab").
    case notClaudeTab

    init(hasTab: Bool, isClaudeTab: Bool, isOpen: Bool) {
        if !hasTab {
            self = .noTab
        } else if isClaudeTab || isOpen {
            self = .available
        } else {
            self = .notClaudeTab
        }
    }

    var isAvailable: Bool {
        self == .available
    }
}
