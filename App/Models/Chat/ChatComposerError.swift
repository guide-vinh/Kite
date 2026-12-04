import Foundation

/// Why the Chat composer's message or Stop did not reach the session (CHATSEND), shown under the composer.
enum ChatComposerError: Error, LocalizedError, Equatable {
    /// Claude Code is not in the tab's foreground (it quit, or another program runs there): nothing was typed, or the
    /// Return after the paste was not pressed.
    case claudeNotRunning
    /// Stop found no Claude Code to interrupt.
    case stopNotSent

    var errorDescription: String? {
        message()
    }

    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .claudeNotRunning:
            String(
                localized: "chat.composer.error.notRunning",
                defaultValue: "Not sent: Claude Code isn't running in this tab's terminal.",
                table: "Chat", bundle: bundle, locale: locale
            )
        case .stopNotSent:
            String(
                localized: "chat.composer.error.stop",
                defaultValue: "Couldn't stop: Claude Code isn't running in this tab's terminal.",
                table: "Chat", bundle: bundle, locale: locale
            )
        }
    }
}
