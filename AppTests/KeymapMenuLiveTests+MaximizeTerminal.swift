import AppKit
@testable import Kite
import Testing

/// View > Tool Windows > Maximize Terminal in the hosted app's real main menu (same serialized suite as the other
/// preset-switching tests, brief 42 A items 4, 5): after Terminal and a divider, in the Tool Windows submenu, with the
/// preset's key (JetBrains ⇧⌘', Kite classic ⇧⌘↩), unchecked without a maximized key window; Search Everywhere's
/// Actions find it by "maximize" and by "terminal".
extension KeymapMenuLiveTests {
    private static var maximizeTitle: String {
        ToolWindowCommands.maximizeTerminalTitle()
    }

    private func maximizeItem() async throws -> NSMenuItem {
        let matching = try await MainMenuProbe.allItems().filter { $0.title == Self.maximizeTitle }
        try #require(matching.count == 1, "\(matching.count) Maximize Terminal items")
        return try #require(matching.first)
    }

    @Test func maximizeTerminalSitsAfterTerminalWithThePresetKey() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        for preset in [KeymapPreset.kiteClassic, .jetBrains] {
            #expect(try await switchTo(preset), "\(preset)")
            let shortcut = ShortcutRegistry.keymap(for: preset).shortcut(for: .toggleMaximizeTerminal)
            #expect(await waitUntil {
                guard let item = try? await self.maximizeItem() else {
                    return false
                }
                return Self.hasKey(item, shortcut)
            }, "\(preset)")
            let item = try await maximizeItem()
            let expectedKey = preset == .jetBrains ? "'" : "\r"
            #expect(item.keyEquivalent == expectedKey, "\(preset)")
            #expect(item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask) == [.command, .shift])
            #expect(item.state == .off, "\(preset): no maximized key window in the test host")
            let menu = try #require(item.menu)
            let index = menu.index(of: item)
            #expect(index >= 2, "\(preset)")
            #expect(menu.items[index - 1].isSeparatorItem, "\(preset): a divider before it")
            #expect(menu.items[index - 2].title == ToolWindow.terminal.title(), "\(preset): right after Terminal")
        }
        #expect(try await switchTo(original))
    }

    @Test(arguments: ["maximize", "terminal"])
    func searchEverywhereActionsFindMaximizeTerminal(query: String) async throws {
        _ = try await maximizeItem() // The menu is built.
        let provider = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions
        let entries = provider.actions()
        let entry = try #require(entries.first { $0.title == Self.maximizeTitle })
        #expect(entry.menuTitle == String(localized: "menu.view.toolWindows", table: "Workspace"))
        let found = SearchEverywhereRanking.actions(entries, query: query, recent: [])
        let isFound = found.contains { item in
            guard case let .action(action, _) = item else { return false }
            return action == entry
        }
        #expect(isFound, "\(query)")
    }
}
