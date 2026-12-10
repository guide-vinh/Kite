import CoreKit
import Foundation

/// The Command History card's texts (FR-TERM-21), from the Terminal string table in the view's language.
enum CommandHistoryText {
    static func title(bundle: Bundle, locale: Locale) -> String {
        String(localized: "terminal.history.title", table: "Terminal", bundle: bundle, locale: locale)
    }

    static func placeholder(bundle: Bundle, locale: Locale) -> String {
        String(localized: "terminal.history.placeholder", table: "Terminal", bundle: bundle, locale: locale)
    }

    static func footer(bundle: Bundle, locale: Locale) -> String {
        String(localized: "terminal.history.footer", table: "Terminal", bundle: bundle, locale: locale)
    }

    static func clearButton(bundle: Bundle, locale: Locale) -> String {
        String(localized: "terminal.history.clear", table: "Terminal", bundle: bundle, locale: locale)
    }

    static func notice(_ notice: CommandHistoryNotice, bundle: Bundle, locale: Locale) -> String {
        switch notice {
        case .recordingOff:
            String(localized: "terminal.history.recordingOff", table: "Terminal", bundle: bundle, locale: locale)
        case .integrationOff:
            String(localized: "terminal.history.integrationOff", table: "Terminal", bundle: bundle, locale: locale)
        case let .integrationUnavailable(error):
            integrationUnavailable(reason: error.message(locale: locale), bundle: bundle, locale: locale)
        case let .unsupportedShell(name):
            String(
                localized: "terminal.history.unsupportedShell",
                defaultValue: "Command history needs zsh; your shell: \(name)",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case .waiting:
            String(localized: "terminal.history.waiting", table: "Terminal", bundle: bundle, locale: locale)
        }
    }

    /// The install error's note; `reason` is the error's message in the same language.
    private static func integrationUnavailable(reason: String, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "terminal.history.integrationUnavailable",
            defaultValue: "Command history needs shell integration, which could not be set up: \(reason)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    static func message(_ message: CommandHistoryMessage, bundle: Bundle, locale: Locale) -> String {
        switch message {
        case let .error(error):
            error.message(locale: locale)
        case let .notice(notice):
            Self.notice(notice, bundle: bundle, locale: locale)
        case .empty:
            String(localized: "terminal.history.empty", table: "Terminal", bundle: bundle, locale: locale)
        case .noMatches:
            String(localized: "terminal.history.noMatches", table: "Terminal", bundle: bundle, locale: locale)
        }
    }

    /// "exit 2" for a command that failed.
    static func exitStatus(_ status: Int32, bundle: Bundle, locale: Locale) -> String {
        let value = Int(status)
        return String(
            localized: "terminal.history.exit", defaultValue: "exit \(value)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// "×3" for a command run three times.
    static func runCount(_ count: Int, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "terminal.history.runCount", defaultValue: "×\(count)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// VoiceOver's row: the full command, when it ran, and its exit status and run count when they show.
    static func rowLabel(_ entry: CommandHistoryEntry, time: String, bundle: Bundle, locale: Locale) -> String {
        var parts = [entry.command, time]
        if let status = entry.lastExitStatus, status != 0 {
            parts.append(exitStatus(status, bundle: bundle, locale: locale))
        }
        if entry.runCount > 1 {
            let count = entry.runCount
            parts.append(String(
                localized: "terminal.history.runCount.accessibility", defaultValue: "run \(count) times",
                table: "Terminal", bundle: bundle, locale: locale
            ))
        }
        return parts.joined(separator: ", ")
    }

    static func clearTitle(project: String, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "terminal.history.clear.title", defaultValue: "Clear the command history of “\(project)”?",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }
}
