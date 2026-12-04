import Foundation

/// Why the Chat composer's message or Stop did not reach the session (CHATSEND), shown under the composer.
enum ChatComposerError: Error, LocalizedError, Equatable {
    /// Claude Code is not in the tab's foreground (it quit, or another program runs there): nothing was typed, or the
    /// Return after the paste was not pressed.
    case claudeNotRunning
    /// The program in the terminal has bracketed paste off (Claude Code turns it on at its prompt): a message of
    /// several lines could not arrive as one prompt, so nothing was typed.
    case pasteNotBracketed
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
        case .pasteNotBracketed:
            String(
                localized: "chat.composer.error.notBracketed",
                defaultValue: "Not sent: the terminal isn't taking pasted text. Try again at Claude's prompt.",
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
