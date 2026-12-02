import Foundation

/// The Chat view's empty, error and notice texts (CHATVIEW, design §2), from the `Chat` table.
extension ChatText {
    static func locating(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.locating", defaultValue: "Looking for this session…", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func notAgentTabTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.notAgent.title", defaultValue: "No Claude Code session", table: "Chat",
            bundle: bundle, locale: locale
        )
    }

    static func notAgentTabMessage(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.notAgent.message", defaultValue: "Chat works with Claude Code running in this tab.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func notFoundTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.notFound.title", defaultValue: "Kite couldn't find this session's files.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func notFoundFolders(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.notFound.folders", defaultValue: "Folders looked in:", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func chooseFolder(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.chooseFolder", defaultValue: "Choose Folder…", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func showInTerminal(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.showInTerminal", defaultValue: "Show in Terminal", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func missingTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.missing.title", defaultValue: "This conversation's file isn't there.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func missingMessage(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.missing.message",
            defaultValue: """
            Claude Code deletes sessions older than its cleanupPeriodDays setting. With cleanupPeriodDays set to 0, \
            or with --no-session-persistence, it saves no conversation at all.
            """,
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func failedTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.failed.title", defaultValue: "Kite couldn't read this conversation.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func empty(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.state.empty", defaultValue: "No messages yet.", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func fileRemoved(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.notice.fileRemoved",
            defaultValue: """
            This conversation's file was removed (Claude Code deletes sessions older than its cleanupPeriodDays \
            setting). The messages above were read before.
            """,
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func truncated(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let size = Int64(Limits.chatTranscriptShownBytes).formatted(.byteCount(style: .memory).locale(locale))
        return String(
            localized: "chat.notice.truncated", defaultValue: "Showing the last \(size) of this conversation",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func loadingEarlier(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.notice.loadingEarlier", defaultValue: "Loading earlier messages…", table: "Chat",
            bundle: bundle, locale: locale
        )
    }
}
