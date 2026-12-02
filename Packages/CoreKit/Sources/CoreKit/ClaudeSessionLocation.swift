import Foundation

/// Where a running Claude Code process's session files are (CHATVIEW, design §2), for the Chat view's states.
public enum ClaudeSessionLocation: Sendable, Equatable {
    /// The pid record matched and its transcript file exists.
    case located(ClaudeSessionMatch, transcript: URL)
    /// The pid record matched but its transcript is not there: removed by Claude Code's retention, or the session is
    /// not saved (`cleanupPeriodDays: 0`, `--no-session-persistence`).
    case transcriptMissing(ClaudeSessionMatch)
    /// No candidate config folder holds a pid record of this process; the folders looked in, in order, each once.
    case notFound(foldersSearched: [URL])
}
