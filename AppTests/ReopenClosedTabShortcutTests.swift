@testable import Kite
import SwiftUI
import Testing

/// REOPENTAB: Reopen Closed Tab's ⌥⇧⌘T in both presets, with no conflict; ⇧⌘T stays New AI Session.
struct ReopenClosedTabShortcutTests {
    private static let key = Shortcut(key: "t", modifiers: [.option, .shift, .command])

    @Test(arguments: KeymapPreset.allCases)
    func optionShiftCommandTReopensAndNothingElseUsesIt(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .reopenClosedTab) == Self.key)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.reopenClosedTab])
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
        #expect(ShortcutRegistry.context(of: .reopenClosedTab) == .global, "acts with a terminal focused too")
    }

    @Test(arguments: KeymapPreset.allCases)
    func shiftCommandTStaysNewAISession(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .newAISession) == Shortcut(key: "t", modifiers: [.command, .shift]))
    }
}
