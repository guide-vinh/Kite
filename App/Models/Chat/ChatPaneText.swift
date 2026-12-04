import Foundation

/// The texts around the Chat view (CHATVIEW, design §9): the pane header (B), the tab bar's toggle and A's control,
/// A's footer and the menu item, from the `Chat` table. A shortcut is shown as the current keymap has it.
enum ChatPaneText {
    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.pane.title", defaultValue: "Chat", table: "Chat", bundle: bundle, locale: locale)
    }

    static func readOnly(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.pane.readOnly", defaultValue: "sends to this tab's terminal", table: "Chat",
            bundle: bundle, locale: locale
        )
    }

    static func maximize(isMaximized: Bool, bundle: Bundle = .main, locale: Locale = .current) -> String {
        isMaximized
            ? String(
                localized: "chat.pane.restore", defaultValue: "Show Chat Beside the Terminal", table: "Chat",
                bundle: bundle, locale: locale
            )
            : String(
                localized: "chat.pane.maximize", defaultValue: "Maximize Chat", table: "Chat", bundle: bundle,
                locale: locale
            )
    }

    static func close(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.pane.close", defaultValue: "Close Chat", table: "Chat", bundle: bundle, locale: locale)
    }

    /// The menu item and Settings → Keymap's name.
    static func toggle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.menu.toggle",
            defaultValue: "Toggle Chat",
            table: "Chat",
            bundle: bundle,
            locale: locale
        )
    }

    /// The toggle's hint: what a click does, with the key; or why it is off.
    static func toggleHelp(
        availability: ChatToggleAvailability, isOpen: Bool, keymap: Keymap, bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        guard availability.isAvailable else {
            return ChatText.notAgentTabMessage(bundle: bundle, locale: locale)
        }
        let key = keymap.shortcut(for: .toggleChat)?.displayText(bundle: bundle, locale: locale)
        switch (isOpen, key) {
        case let (false, key?):
            return String(
                localized: "chat.toggle.show.key", defaultValue: "Show Chat (\(key))", table: "Chat", bundle: bundle,
                locale: locale
            )
        case let (true, key?):
            return String(
                localized: "chat.toggle.hide.key", defaultValue: "Hide Chat (\(key))", table: "Chat", bundle: bundle,
                locale: locale
            )
        case (false, nil):
            return String(
                localized: "chat.toggle.show", defaultValue: "Show Chat", table: "Chat", bundle: bundle, locale: locale
            )
        case (true, nil):
            return String(
                localized: "chat.toggle.hide", defaultValue: "Hide Chat", table: "Chat", bundle: bundle, locale: locale
            )
        }
    }

    static func terminalSegment(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.segment.terminal", defaultValue: "Terminal", table: "Chat", bundle: bundle, locale: locale
        )
    }

    /// A's footer: the key back to the terminal (CHATSEND: typing is the composer's now).
    static func typeInTerminal(keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let key = keymap.shortcut(for: .toggleChat)?.displayText(bundle: bundle, locale: locale) else {
            return String(
                localized: "chat.footer.typeInTerminal", defaultValue: "Back to the terminal", table: "Chat",
                bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "chat.footer.typeInTerminal.key", defaultValue: "Back to the terminal · \(key)", table: "Chat",
            bundle: bundle, locale: locale
        )
    }
}
