import Foundation

/// The Chat composer's texts (CHATSEND), from the `Chat` table.
enum ChatComposerText {
    static func placeholder(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.placeholder", bundle, locale)
    }

    static func label(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.label", bundle, locale)
    }

    static func send(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.send", bundle, locale)
    }

    static func sendHelp(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let key = ShortcutRegistry.chatSend.displayText(bundle: bundle, locale: locale)
        return String(
            localized: "chat.composer.send.help", defaultValue: "Send to Claude in this tab's terminal (\(key))",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func stop(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.stop", bundle, locale)
    }

    static func stopHelp(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let key = ShortcutRegistry.chatStop.displayText(bundle: bundle, locale: locale)
        return String(
            localized: "chat.composer.stop.help", defaultValue: "Stop Claude: presses Esc in the terminal (\(key))",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func sending(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.sending", bundle, locale)
    }

    static func waiting(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.waiting", bundle, locale)
    }

    static func showTerminal(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.waiting.show", bundle, locale)
    }

    static func dismissError(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("chat.composer.error.dismiss", bundle, locale)
    }

    private static func text(_ key: String.LocalizationValue, _ bundle: Bundle, _ locale: Locale) -> String {
        String(localized: key, table: "Chat", bundle: bundle, locale: locale)
    }
}
