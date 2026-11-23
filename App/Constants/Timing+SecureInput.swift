import Foundation

/// When the focused terminal's pty is checked for a password prompt (FR-TERM-88, `TerminalTabsViewModel+SecureInput`).
extension Timing {
    /// After the focused tab's output or the user's typing, the check waits this long, so a burst of output is checked
    /// once. A program turns echo off before it prints its prompt, so the check after the prompt's output sees it.
    static let terminalSecretPromptCheckDelay: Duration = .milliseconds(40)
    /// While the focused tab is at a password prompt, it is checked again at this interval (a prompt that ends without
    /// output, e.g. on a timeout, turns secure input off within one interval).
    static let terminalSecretPromptPollInterval: Duration = .milliseconds(500)
}
