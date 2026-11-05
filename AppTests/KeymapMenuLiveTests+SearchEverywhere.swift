import AppKit
@testable import Kite
import Testing

/// Round C in the hosted app's real main menu (same serialized suite as the other preset-switching tests): Go to File
/// and Find Action keep their keys from the keymap in both presets, and an action read by Search Everywhere still runs
/// its real item after SwiftUI replaced that item (a preset switch rebuilds the menu).
extension KeymapMenuLiveTests {
    private static func item(titled title: String) async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.allItems().filter { $0.title == title }
        try #require(matching.count == 1, "\(title): \(matching.count) items")
        return try #require(matching.first)
    }

    @Test func goToFileAndFindActionCarryThePresetKeys() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        let goToFile = String(localized: "search.menu.openQuickly", table: "Search")
        let findAction = String(localized: "search.menu.findAction", table: "Search")
        for preset in [KeymapPreset.kiteClassic, .jetBrains] {
            #expect(try await switchTo(preset), "\(preset)")
            let keymap = ShortcutRegistry.keymap(for: preset)
            #expect(await waitUntil {
                guard let open = try? await Self.item(titled: goToFile),
                      let find = try? await Self.item(titled: findAction)
                else {
                    return false
                }
                return Self.hasKey(open, keymap.shortcut(for: .quickOpen))
                    && Self.hasKey(find, keymap.shortcut(for: .findAction))
            }, "\(preset)")
            let find = try await Self.item(titled: findAction)
            #expect(find.keyEquivalent == (preset == .jetBrains ? "a" : "p"), "\(preset)")
            #expect(find.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.command, .shift])
            #expect(try await find.menu === Self.item(titled: goToFile).menu, "both in the File menu")
        }
        #expect(try await switchTo(original))
    }

    @Test func anActionRunsItsRealItemAfterSwiftUIReplacedIt() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        let provider = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions
        let biggerTitle = String(localized: "menu.view.bigger")
        let entry = try #require(provider.actions().first { $0.title == biggerTitle })
        let other: KeymapPreset = original == .jetBrains ? .kiteClassic : .jetBrains
        let originalBigger = try #require(try await MainMenuProbe.appKeymap().shortcut(for: .codeFontBigger))
        let before = try MainMenuProbe.upToDateItem(for: originalBigger)
        #expect(try await switchTo(other))
        #expect(try await switchTo(original))
        let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: .codeFontBigger))
        let after = try MainMenuProbe.upToDateItem(for: shortcut)
        #expect(after !== before, "SwiftUI replaced the item")
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: after)
        let ran = provider.perform(entry)
        restore()
        #expect(ran)
        #expect(recorder.calls == 1, "the entry read before the switch ran the current item")
    }
}
