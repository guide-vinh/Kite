import Foundation

/// The line that resumes an AI session in a terminal tab (G4): `claude --resume <id>` or `codex resume <id>`, or,
/// without a usable id, the tool's own session picker (`claude --resume`, `codex resume`). Pure
/// (`AgentResumeLineTests`).
///
/// The id comes only from the tool's own session files as Kite reads them (FR-TERM-89), never from message text. It
/// is typed only when it has the form both tools write, a UUID (`8-4-4-4-12` hexadecimal), and then through
/// `ShellWord`; anything else falls back to the picker, so a wrong or tampered id never reaches the shell.
public enum AgentResumeLine {
    /// Claude Code's option that resumes a session; alone it opens the picker.
    public static let claudeResumeOption = "--resume"
    /// Codex's subcommand that resumes a session; alone it opens the picker.
    public static let codexResumeSubcommand = "resume"
    /// The length of a UUID's text form (`8-4-4-4-12`).
    private static let sessionIDLength = 36
    private static let separator = " "

    /// The tool's picker: `claude --resume` or `codex resume`.
    public static func picker(for kind: AgentToolKind) -> String {
        switch kind {
        case .claude: [kind.command, claudeResumeOption].joined(separator: separator)
        case .codex: [kind.command, codexResumeSubcommand].joined(separator: separator)
        }
    }

    /// The picker followed by `sessionID` when it is a valid id; the picker alone otherwise.
    public static func line(for kind: AgentToolKind, sessionID: String?) -> String {
        guard let sessionID, isValidSessionID(sessionID), let word = ShellWord.quoted(sessionID) else {
            return picker(for: kind)
        }
        return [picker(for: kind), word].joined(separator: separator)
    }

    /// Whether `id` has a UUID's text form (either letter case), the form Claude Code and Codex give their sessions.
    public static func isValidSessionID(_ id: String) -> Bool {
        id.utf8.count == sessionIDLength && UUID(uuidString: id) != nil
    }
}
