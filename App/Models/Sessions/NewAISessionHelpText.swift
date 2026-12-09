import Foundation

/// The New AI Session button's tooltip: "New AI Session (⇧⌘T)", with the shortcut read from the current keymap; just
/// "New AI Session" when the action is unbound.
enum NewAISessionHelpText {
    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the shortcut.
    static func text(keymap: Keymap, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let shortcut = keymap.shortcut(for: .newAISession)?.displayText(bundle: bundle, locale: locale) else {
            return String(localized: "terminal.newAISession", table: "Terminal", bundle: bundle, locale: locale)
        }
        return String(
            localized: "terminal.newAISession.help",
            defaultValue: "New AI Session (\(shortcut))",
            table: "Terminal",
            bundle: bundle,
            locale: locale
        )
    }

    /// The sparkle's tooltip and VoiceOver value with the agent it starts (step 50 A2): "New AI Session: Codex
    /// (⇧⌘T)", or "New AI Session: Codex" when the action is unbound.
    static func text(
        keymap: Keymap, agent: AIAgentChoice, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let name = agent.title(bundle: bundle, locale: locale)
        guard let shortcut = keymap.shortcut(for: .newAISession)?.displayText(bundle: bundle, locale: locale) else {
            return String(
                localized: "terminal.newAISession.agent", defaultValue: "New AI Session: \(name)",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "terminal.newAISession.agentHelp", defaultValue: "New AI Session: \(name) (\(shortcut))",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// The chevron's tooltip and VoiceOver label: "Choose AI Agent".
    static func chooseAgent(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.newAISession.chooseAgent", table: "Terminal", bundle: bundle, locale: locale)
    }

    /// While the tool check runs (brief 41 B3): "Checking for “claude”…", the button's tooltip and VoiceOver value.
    static func checking(toolName: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "terminal.newAISession.checking",
            defaultValue: "Checking for “\(toolName)”…",
            table: "Terminal",
            bundle: bundle,
            locale: locale
        )
    }
}
