import AppKit
@testable import Kite
import Testing

/// Round A2's menu items in the hosted app's real main menu, in both presets (same serialized suite as the other
/// preset-switching tests): ⌘E reaches Recent Files (JetBrains) or Use Selection for Find (Kite classic) through
/// `NSApp.sendEvent` with a terminal view first responder, and the new items' keys (shifted, arrows, brackets) match
/// real key events.
extension KeymapMenuLiveTests {
    private static func title(of action: ShortcutAction) -> String {
        switch action {
        case .recentFiles: String(localized: "search.menu.recentFiles", table: "Search")
        case .useSelectionForFind: String(localized: "editor.menu.useSelectionForFind", table: "Editor")
        case .replace: String(localized: "editor.menu.replace", table: "Editor")
        case .goToLine: String(localized: "editor.menu.goToLine", table: "Editor")
        case .toggleLineComment: String(localized: "editor.menu.toggleLineComment", table: "Editor")
        case .duplicateLine: String(localized: "editor.menu.duplicateLine", table: "Editor")
        case .moveLineUp: String(localized: "editor.menu.moveLineUp", table: "Editor")
        case .moveLineDown: String(localized: "editor.menu.moveLineDown", table: "Editor")
        case .selectNextOccurrence: String(localized: "editor.menu.selectNextOccurrence", table: "Editor")
        case .foldRegion: String(localized: "editor.menu.fold", table: "Editor")
        case .unfoldRegion: String(localized: "editor.menu.unfold", table: "Editor")
        case .foldAll: String(localized: "editor.menu.foldAll", table: "Editor")
        case .unfoldAll: String(localized: "editor.menu.unfoldAll", table: "Editor")
        default: "\(action)"
        }
    }

    /// JetBrains: ⌘E runs File > Recent Files…; Kite classic: Edit > Use Selection for Find. The real key event goes
    /// through `NSApp.sendEvent` (the target swapped for a recorder after `MainMenuProbe.upToDateItem(for:)`), each
    /// engine's real terminal view (SwiftTerm's, Kite's `TerminalGridView`) is its window's first responder and
    /// declines the key, and the shell gets no bytes. Limitation (as in `KeymapKeyDispatchTests`): the test host has no
    /// key window, so the terminal half is the view's own `performKeyEquivalent`.
    @Test(arguments: TerminalEngineChoice.allCases)
    func commandEWithTerminalFocusRunsItsMenuItemInEachPreset(engine: TerminalEngineChoice) async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        let expected: [(KeymapPreset, ShortcutAction)] = [
            (.jetBrains, .recentFiles),
            (.kiteClassic, .useSelectionForFind),
        ]
        for (preset, action) in expected {
            #expect(try await switchTo(preset), "\(preset)")
            let shortcut = try #require(ShortcutRegistry.keymap(for: preset).shortcut(for: action))
            #expect(shortcut.displayText() == "⌘E")
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            #expect(item.title == Self.title(of: action), "\(preset)")
            let recorder = MenuActionRecorder()
            let restore = recorder.swap(into: item)
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
            restore()
            #expect(recorder.calls == 1, "\(preset): \(action)")
            #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
        #expect(try await switchTo(original))
    }

    /// Each new Edit menu item has its preset's key on the real `NSMenuItem`, and a real key event of that key (⌥⇧↑ /
    /// ⌥⇧↓ in JetBrains, ⌥⌘[ / ⌥⌘] in Kite classic, ⌘R / ⌥⌘F, ⌘L, ⌘/, ⌘D, ⌃G / ⌥⌘E; the View menu's folding keys
    /// ⌘- / ⌘= / ⇧⌘- / ⇧⌘= and ⌥⌘← / ⌥⌘→ / ⌥⇧⌘← / ⌥⇧⌘→) runs that exact item through the main menu.
    @Test(arguments: KeymapPreset.allCases)
    func newEditItemsMatchTheirRealKeyEvents(preset: KeymapPreset) async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        #expect(try await switchTo(preset))
        let keymap = ShortcutRegistry.keymap(for: preset)
        let mainMenu = try #require(NSApp.mainMenu)
        let actions: [ShortcutAction] = [
            .moveLineUp,
            .moveLineDown,
            .replace,
            .goToLine,
            .toggleLineComment,
            .duplicateLine,
            .selectNextOccurrence,
            .foldRegion,
            .unfoldRegion,
            .foldAll,
            .unfoldAll,
        ]
        for action in actions {
            let shortcut = try #require(keymap.shortcut(for: action), "\(preset) \(action)")
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            #expect(item.title == Self.title(of: action), "\(preset) \(shortcut.displayText())")
            let recorder = MenuActionRecorder()
            let restore = recorder.swap(into: item)
            let handled = try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut))
            restore()
            #expect(handled, "\(preset) \(action) \(shortcut.displayText())")
            #expect(recorder.calls == 1, "\(preset) \(action) \(shortcut.displayText())")
        }
        #expect(try await switchTo(original))
    }
}
