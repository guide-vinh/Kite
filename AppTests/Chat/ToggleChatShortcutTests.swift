import AppKit
@testable import Kite
import Testing

/// CHATVIEW P4: ⌃⌘C "Toggle Chat", the same key in both presets, a `.global` key (it acts from the terminal, the
/// editor and Chat in place of the terminal), no conflict, not reserved, one menu item, disabled without a Claude Code
/// tab, and every text around Chat in English and Vietnamese.
@MainActor
struct ToggleChatShortcutTests {
    private static let key = Shortcut(key: "c", modifiers: [.control, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlCommandCInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .toggleChat) == Self.key)
        #expect(ShortcutRegistry.context(of: .toggleChat) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.toggleChat])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func exactlyOneMenuItemDisabledWithoutAClaudeCodeTab() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(item.title == "Toggle Chat")
        #expect(!item.isEnabled)
    }

    @Test(arguments: ["en", "vi"])
    func textsAreLocalized(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let texts = [
            ShortcutAction.toggleChat.title(bundle: bundle, locale: locale),
            ChatPaneText.toggle(bundle: bundle, locale: locale),
            ChatPaneText.readOnly(bundle: bundle, locale: locale),
            ChatPaneText.maximize(isMaximized: false, bundle: bundle, locale: locale),
            ChatPaneText.maximize(isMaximized: true, bundle: bundle, locale: locale),
            ChatPaneText.close(bundle: bundle, locale: locale),
            ChatPaneText.terminalSegment(bundle: bundle, locale: locale),
            ChatPaneText.toggleHelp(availability: .available, isOpen: false, keymap: keymap, bundle: bundle),
            ChatPaneText.toggleHelp(availability: .available, isOpen: true, keymap: keymap, bundle: bundle),
            ChatPaneText.typeInTerminal(keymap: keymap, bundle: bundle, locale: locale),
        ] + ChatLayout.allCases.map { $0.title(bundle: bundle, locale: locale) }
        #expect(!texts.contains { $0.hasPrefix("chat.") || $0.hasPrefix("settings.") }, "\(texts)")
        #expect(Set(texts.dropFirst(2)).count == texts.count - 2, "each says something of its own")
        #expect(ChatPaneText.typeInTerminal(keymap: keymap, bundle: bundle, locale: locale).hasSuffix("⌃⌘C"))
        let off = ChatPaneText.toggleHelp(availability: .notClaudeTab, isOpen: false, keymap: keymap, bundle: bundle)
        #expect(off == ChatText.notAgentTabMessage(bundle: bundle, locale: locale), "the hint says why it is off")
        if language == "en" {
            #expect(ShortcutAction.toggleChat.title(bundle: bundle) == "Toggle Chat")
            #expect(ChatPaneText.typeInTerminal(keymap: keymap, bundle: bundle) == "Type in the terminal · ⌃⌘C")
        }
    }
}
