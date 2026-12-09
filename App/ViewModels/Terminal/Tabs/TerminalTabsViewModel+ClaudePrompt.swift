import CoreKit
import Foundation

/// Typing at a tab's Claude Code prompt for the user: the one path that Send to Coordinator… (G9, `+Coordinator`) and
/// the Chat composer (CHATSEND) share. Text goes in only as a paste (`TerminalSession.insert(text:)`: bracketed when
/// the program set mode 2004, as Claude Code does) and keys only as single presses, and only once the probe sees Claude
/// Code in the tab's foreground: never at a shell prompt or into another program. Nothing typed is logged.
extension TerminalTabsViewModel {
    /// The tab's session while Claude Code runs in its foreground, after the probe; `nil` when the workspace closed,
    /// the tab ended, its foreground is the shell or another program, or the tab or its session changed meanwhile.
    func claudePromptSession(of tab: TerminalTab) async -> (any TerminalSession)? {
        guard !isClosed, tab.isRunning, let session = tab.session,
              case let .running(names, includesClaude, includesCodex) = await session.foregroundActivity(),
              TerminalAgentKind.detect(
                  processNames: names, includesClaude: includesClaude, includesCodex: includesCodex
              ) == .claude,
              !isClosed, tab.session === session, tabs.contains(where: { $0 === tab })
        else {
            return nil
        }
        return session
    }

    /// The Chat composer's paste (CHATSEND): `text` at the Claude Code prompt of the tab `id`, only as one bracketed
    /// paste, so the Return the composer presses next always comes after it. Never with Return. Returns once Claude
    /// Code answered the paste with output (it read the paste and redrew) or `Timing.chatComposerPasteReadLimit`
    /// passed, so that Return never arrives in the same read as the paste's end (`TerminalOutputWatch`).
    func pasteToSubmit(
        _ text: String, inTab id: UUID, sleep: @escaping @Sendable (Duration) async throws -> Void
    ) async -> ClaudePromptPaste {
        guard let tab = tabs.first(where: { $0.id == id }), let session = await claudePromptSession(of: tab) else {
            return .claudeNotRunning
        }
        guard session.isBracketedPasteOn else {
            return .notBracketed
        }
        _ = await tab.outputWatch.output(
            after: { session.insert(text: text) }, within: Timing.chatComposerPasteReadLimit, sleep: sleep
        )
        return .pasted
    }

    /// Presses `key` in the tab `id` while Claude Code runs there. Returns whether it pressed.
    func pressInClaude(_ key: TerminalSessionKey, inTab id: UUID) async -> Bool {
        guard let tab = tabs.first(where: { $0.id == id }), let session = await claudePromptSession(of: tab) else {
            return false
        }
        session.press(key)
        return true
    }
}
