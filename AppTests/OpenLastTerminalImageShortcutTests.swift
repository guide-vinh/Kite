import AppKit
@testable import Kite
import Testing

/// G11: ⌥⌘I "Open Last Image in Terminal Output", the same key in both presets, a `.terminal` key, no conflict, not
/// reserved, one menu item, disabled without a focused terminal, and localized.
@MainActor
struct OpenLastTerminalImageShortcutTests {
    private static let key = Shortcut(key: "i", modifiers: [.option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func optionCommandIInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .openLastTerminalImage) == Self.key)
        #expect(ShortcutRegistry.context(of: .openLastTerminalImage) == .terminal)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.openLastTerminalImage])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.openLastTerminalImage.title(bundle: english) == "Open Last Image in Terminal Output")
        #expect(ShortcutAction.openLastTerminalImage.title(bundle: vietnamese) == "Mở ảnh cuối trong đầu ra terminal")
    }

    @Test func exactlyOneMenuItemDisabledWithoutAFocusedTerminal() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(item.title == "Open Last Image in Terminal Output")
        #expect(!item.isEnabled)
    }
}
