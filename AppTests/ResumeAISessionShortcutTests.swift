import AppKit
@testable import Kite
import Testing

/// G4, FR-TERM-95: ⌃⌥⌘T "Resume AI Session…", the same key in both presets, no conflict, not reserved, one menu
/// item after New AI Session, disabled without a project window, and localized.
@MainActor
struct ResumeAISessionShortcutTests {
    private static let key = Shortcut(key: "t", modifiers: [.control, .option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlOptionCommandTInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .resumeAISession) == Self.key)
        #expect(ShortcutRegistry.context(of: .resumeAISession) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.resumeAISession])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.resumeAISession.title(bundle: english) == "Resume AI Session")
        #expect(ShortcutAction.resumeAISession.title(bundle: vietnamese) == "Tiếp tục phiên AI")
        let menu = "terminal.menu.resumeAISession"
        #expect(english.localizedString(forKey: menu, value: nil, table: "Terminal") == "Resume AI Session…")
        #expect(vietnamese.localizedString(forKey: menu, value: nil, table: "Terminal") == "Tiếp tục phiên AI…")
    }

    @Test func exactlyOneMenuItemBesideNewAISession() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == String(localized: "terminal.menu.resumeAISession", table: "Terminal"))
        let newSession = try #require(try await MainMenuProbe.items(key: "t", modifiers: [.command, .shift]).first)
        let menu = try #require(item.menu)
        #expect(menu === newSession.menu)
        // G5: New AI Session in New Worktree… sits between them.
        #expect(menu.index(of: item) == menu.index(of: newSession) + 2, "after New AI Session and its worktree item")
    }

    /// No project window, so no terminal tab: the item is disabled.
    @Test func theMenuItemIsDisabledWithoutAProjectWindow() throws {
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(!item.isEnabled)
    }
}
