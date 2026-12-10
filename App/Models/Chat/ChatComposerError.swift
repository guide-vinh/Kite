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
    /// A pasted or dropped image is larger than `maxBytes` (`Limits.chatImageMaxBytes`, CHATIMAGE): not added.
    case imageTooLarge(maxBytes: Int)
    /// An image of a type Claude Code does not read (not PNG, JPEG, GIF or WebP), or an unreadable file: not added.
    case imageUnsupported
    /// A pasted image's temp file could not be written: nothing was sent.
    case imageNotSaved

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
        case let .imageTooLarge(maxBytes):
            imageTooLarge(maxBytes: maxBytes, bundle: bundle, locale: locale)
        case .imageUnsupported:
            String(
                localized: "chat.composer.error.imageUnsupported",
                defaultValue: "Not added: only PNG, JPEG, GIF and WebP images can be sent to Claude.",
                table: "Chat", bundle: bundle, locale: locale
            )
        case .imageNotSaved:
            String(
                localized: "chat.composer.error.imageNotSaved",
                defaultValue: "Not sent: the pasted image couldn't be saved for Claude Code.",
                table: "Chat", bundle: bundle, locale: locale
            )
        }
    }

    private func imageTooLarge(maxBytes: Int, bundle: Bundle, locale: Locale) -> String {
        let size = ByteCountFormatter.string(fromByteCount: Int64(maxBytes), countStyle: .file)
        return String(
            localized: "chat.composer.error.imageTooLarge",
            defaultValue: "Not added: images larger than \(size) can't be sent.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }
}
