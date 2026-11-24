import AppKit
@testable import Kite
import Testing

/// Round B's View > Tool Windows items in the hosted app's real main menu, in both presets (same serialized suite as
/// the other preset-switching tests): their keys follow the preset live (JetBrains ⌘1 / ⌘0 + the hidden ⌘9 alias / ⌘3 /
/// ⌥F12, Kite classic ⌘1 / ⌘2 / ⌘3 / ⌃`; ⌘3 is the plain Search item that opens the Find in Files popup), the Terminal
/// key reaches its item through `NSApp.sendEvent` with a terminal view first responder (no bytes to the shell), and
/// every ⌘9 press runs the alias.
extension KeymapMenuLiveTests {
    /// The Tool Windows items (by title, in the View menu's Tool Windows submenu): the three tool windows, the Search
    /// item (it opens the Find in Files popup since step 25 round C2) and the ⌘9 alias.
    private func toolWindowItems() async throws -> (
        items: [ToolWindow: NSMenuItem], search: NSMenuItem, alias: NSMenuItem
    ) {
        let alias = try await MainMenuProbe.aliasItem(ChangesToolWindowAlias.identifier)
        let all = try await MainMenuProbe.allItems()
        func item(titled title: String) throws -> NSMenuItem {
            let matching = all.filter { $0.title == title && $0.identifier != alias.identifier }
                .filter { $0.menu?.supermenu?.items.contains { $0.title == Self.toolWindowsTitle } ?? false }
            try #require(matching.count == 1, "\(title): \(matching.count) items")
            return try #require(matching.first)
        }
        var items: [ToolWindow: NSMenuItem] = [:]
        for toolWindow in ToolWindow.allCases {
            items[toolWindow] = try item(titled: toolWindow.title())
        }
        return try (items, item(titled: ToolWindowCommands.searchTitle()), alias)
    }

    private static var toolWindowsTitle: String {
        String(localized: "menu.view.toolWindows", table: "Workspace")
    }

    @Test func toolWindowItemsCarryThePresetKeysAndSwitchLive() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        for preset in [KeymapPreset.kiteClassic, .jetBrains, .kiteClassic, .jetBrains] {
            #expect(try await switchTo(preset), "\(preset)")
            let keymap = ShortcutRegistry.keymap(for: preset)
            let (items, search, alias) = try await toolWindowItems()
            #expect(await waitUntil {
                ToolWindow.allCases.allSatisfy { toolWindow in
                    items[toolWindow].map { Self.hasKey($0, keymap.shortcut(for: toolWindow.shortcutAction)) } ?? false
                } && Self.hasKey(search, keymap.shortcut(for: .showSearchToolWindow))
                    && Self.hasKey(alias, keymap.shortcut(for: .showChangesToolWindowAlternate))
            }, "\(preset)")
            let current = try await toolWindowItems()
            let texts = current.items.mapValues(Self.keyText)
            let expected: [ToolWindow: String] = preset == .jetBrains
                ? [.files: "1|⌘", .changes: "0|⌘", .run: "4|⌘", .sessions: "|", .terminal: "F12|⌥"]
                : [.files: "1|⌘", .changes: "2|⌘", .run: "4|⌘", .sessions: "|", .terminal: "`|⌃"]
            #expect(texts == expected, "\(preset)")
            #expect(Self.keyText(current.search) == "3|⌘", "\(preset): Search keeps ⌘3")
            #expect(current.search.state == .off, "\(preset): Search is a plain item without a check mark")
            let aliasMenu = try #require(alias.menu)
            let changes = try #require(items[.changes])
            #expect(alias.isHidden && alias.allowsKeyEquivalentWhenHidden)
            #expect(aliasMenu === changes.menu, "\(preset): the alias sits in the Tool Windows submenu")
            #expect(Self.keyText(alias) == (preset == .jetBrains ? "9|⌘" : "|"), "\(preset)")
        }
        #expect(try await switchTo(original))
    }

    /// The Terminal tool window key (JetBrains ⌥F12, Kite classic ⌃`) runs View > Tool Windows > Terminal through
    /// `NSApp.sendEvent` (target swapped for a recorder after `MainMenuProbe.upToDateItem(for:)`) while each engine's
    /// real terminal view (SwiftTerm's, Kite's `TerminalGridView`) is its window's first responder; the view declines
    /// the key and the shell gets no bytes.
    /// Limitation (as in `KeymapKeyDispatchTests`): the test host has no key window, so the terminal half is the view's
    /// own `performKeyEquivalent`.
    @Test(arguments: TerminalEngineChoice.allCases)
    func terminalToolWindowKeyWithTerminalFocusRunsItsItemInEachPreset(engine: TerminalEngineChoice) async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        for preset in [KeymapPreset.jetBrains, .kiteClassic] {
            #expect(try await switchTo(preset), "\(preset)")
            let shortcut = try #require(ShortcutRegistry.keymap(for: preset).shortcut(for: .showTerminalToolWindow))
            #expect(shortcut.displayText() == (preset == .jetBrains ? "⌥F12" : "⌃`"))
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            #expect(item.title == ToolWindow.terminal.title(), "\(preset)")
            let recorder = MenuActionRecorder()
            let restore = recorder.swap(into: item)
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
            restore()
            #expect(recorder.calls == 1, "\(preset): \(shortcut.displayText())")
            #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
        #expect(try await switchTo(original))
    }

    /// JetBrains: every real ⌘9 key-down through `NSApp.sendEvent` runs the hidden Changes alias, with no waiting
    /// for the alias between presses (one main-queue turn): SwiftUI rebuilds the Tool Windows submenu during the key
    /// search and the alias must be back before AppKit compares its keys (the A1-2 synchronous re-add, shared through
    /// `HiddenMenuAlias`). Changes' own key (⌘0) still reaches the Changes item, and Kite classic gives no item ⌘9.
    @Test func everyJetBrainsCommandNinePressRunsTheChangesAlias() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        #expect(try await switchTo(.jetBrains))
        let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
        let alternate = try #require(jetBrains.shortcut(for: .showChangesToolWindowAlternate))
        let recorder = MenuActionRecorder()
        let alias = try await MainMenuProbe.aliasItem(ChangesToolWindowAlias.identifier)
        let restore = recorder.swap(into: alias)
        for _ in 0 ..< Self.aliasPressCount {
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: alternate))
            await Self.oneMainQueueTurn()
        }
        restore()
        #expect(recorder.calls == Self.aliasPressCount)

        let changesKey = try #require(jetBrains.shortcut(for: .showChangesToolWindow))
        let changes = try MainMenuProbe.upToDateItem(for: changesKey)
        #expect(changes.title == ToolWindow.changes.title())
        let changesRecorder = MenuActionRecorder()
        let restoreChanges = changesRecorder.swap(into: changes)
        try NSApp.sendEvent(RealKeyEvent.keyDown(for: changesKey))
        restoreChanges()
        #expect(changesRecorder.calls == 1)

        #expect(try await switchTo(.kiteClassic))
        #expect(ShortcutRegistry.keymap(for: .kiteClassic).shortcut(for: .showChangesToolWindowAlternate) == nil)
        #expect(try await MainMenuProbe.items(for: alternate).isEmpty, "Kite classic: no ⌘9 item")
        #expect(try await switchTo(original))
    }

    /// "key|modifier glyphs" of a menu item, e.g. "0|⌘", "F12|⌥"; "|" without a key.
    private static func keyText(_ item: NSMenuItem) -> String {
        let mask = item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
        let glyphs = [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            .filter { mask.contains($0.0) }.map(\.1).joined()
        let key = item.keyEquivalent.unicodeScalars.first.map { scalar in
            Int(scalar.value) == NSF12FunctionKey ? "F12" : item.keyEquivalent
        } ?? ""
        return "\(key)|\(glyphs)"
    }
}
