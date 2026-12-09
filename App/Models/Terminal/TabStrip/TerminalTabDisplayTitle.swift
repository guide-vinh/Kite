import Foundation

/// What a terminal pill shows for its session title (brief 43 A3): the title with a leading "<shell> — " removed when
/// `<shell>` is the tab's own shell name, so "zsh — Packages" shows "Packages" while "claude — Kite" (a running
/// command, which is information) stays as it is. Nothing left after the prefix: the shell's name. A title that does
/// not start with the shell's name is shown unchanged. The full session title stays on the pill's tooltip and
/// VoiceOver label. Pure (`TerminalTabDisplayTitleTests`).
enum TerminalTabDisplayTitle {
    /// The separator a shell puts between its name and the rest of its title ("zsh — Packages").
    static let separator: Character = "\u{2014}"

    /// - Parameters:
    ///   - sessionTitle: the session's current title (OSC 0 / 2, or the shell's name at first).
    ///   - shellName: the tab's shell, as a name ("zsh") or a path ("/bin/zsh"); `nil` or empty: no rule applies.
    static func make(sessionTitle: String, shellName: String?) -> String {
        guard let shell = shellName.map(baseName), !shell.isEmpty, sessionTitle.hasPrefix(shell) else {
            return sessionTitle
        }
        let afterShell = sessionTitle.dropFirst(shell.count)
        if afterShell.allSatisfy(\.isWhitespace) {
            return shell
        }
        guard let first = afterShell.first, first.isWhitespace else {
            return sessionTitle // "zshrc", "zsh—x": the shell's name is only the start of another word.
        }
        let trimmed = afterShell.drop(while: \.isWhitespace)
        guard trimmed.first == separator else {
            return sessionTitle
        }
        let remainder = trimmed.dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)
        return remainder.isEmpty ? shell : remainder
    }

    /// The mark Claude Code puts at the start of its title ("✳ p1").
    static let agentTitleMark: Character = "\u{2733}"

    /// `title` without a leading `agentTitleMark` and the spaces after it; unchanged when nothing else is left.
    static func droppingAgentTitleMark(_ title: String) -> String {
        guard title.first == agentTitleMark else { return title }
        let rest = title.dropFirst().drop(while: \.isWhitespace)
        return rest.isEmpty ? title : String(rest)
    }

    /// The last path component of `name` ("/bin/zsh" → "zsh"), trimmed.
    static func baseName(_ name: String) -> String {
        let last = name.split(separator: "/", omittingEmptySubsequences: true).last.map(String.init) ?? ""
        return last.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
