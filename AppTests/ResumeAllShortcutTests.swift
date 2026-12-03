import AppKit
@testable import Kite
import Testing

/// AUTORESUME: ⌃⌥⇧⌘T "Resume All AI Sessions", the same key in both presets, no conflict, not reserved, one menu item
/// right after Resume AI Session…, disabled without a project window, and localized.
@MainActor
struct ResumeAllShortcutTests {
    private static let key = Shortcut(key: "t", modifiers: [.control, .option, .shift, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlOptionShiftCommandTInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .resumeAllAISessions) == Self.key)
        #expect(ShortcutRegistry.context(of: .resumeAllAISessions) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.resumeAllAISessions])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.resumeAllAISessions.title(bundle: english) == "Resume All AI Sessions")
        #expect(ShortcutAction.resumeAllAISessions.title(bundle: vietnamese) == "Tiếp tục tất cả phiên AI")
    }

    @Test func oneDisabledMenuItemAfterResume() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        let resume = try #require(try await MainMenuProbe.items(key: "t", modifiers: [.control, .option, .command])
            .first)
        let menu = try #require(item.menu)
        #expect(menu === resume.menu)
        #expect(menu.index(of: item) == menu.index(of: resume) + 1)
        #expect(try !MainMenuProbe.upToDateItem(for: Self.key).isEnabled, "no project window: no offer")
    }
}
