import AppKit
@testable import Kite
import Testing

/// The hosted app's real main menu follows the keymap preset live: switching the app's one `KeymapSettingsViewModel`
/// changes the key equivalents SwiftUI and the ⌘= alias give the items, a key press uses the new keys at once, and in
/// each preset no two menu items share a key equivalent. Serialized: these tests switch the hosted app's preset and
/// put it back (the round A2 editor actions' tests are in `KeymapMenuLiveTests+EditorActions`, round B's tool windows
/// in `KeymapMenuLiveTests+ToolWindows`, same suite).
@MainActor
@Suite(.serialized)
struct KeymapMenuLiveTests {
    /// The menu items named by the brief, found by title so they can be checked in both presets.
    private struct Items {
        let openQuickly: NSMenuItem
        let useSelectionForFind: NSMenuItem
        let bigger: NSMenuItem
        let alias: NSMenuItem
    }

    private static func items(in all: [NSMenuItem]) throws -> Items {
        func titled(_ title: String) throws -> NSMenuItem {
            let matching = all.filter { $0.title == title && $0.identifier != CodeFontBiggerAlias.identifier }
            try #require(matching.count == 1, "\(title): \(matching.count) items")
            return try #require(matching.first)
        }
        return try Items(
            openQuickly: titled(String(localized: "search.menu.openQuickly", table: "Search")),
            useSelectionForFind: titled(String(localized: "editor.menu.useSelectionForFind", table: "Editor")),
            bigger: titled(String(localized: "menu.view.bigger")),
            alias: #require(all.first { $0.identifier == CodeFontBiggerAlias.identifier })
        )
    }

    private func items() async throws -> Items {
        try await Self.items(in: MainMenuProbe.allItems())
    }

    static func hasKey(_ item: NSMenuItem, _ shortcut: Shortcut?) -> Bool {
        guard let shortcut else {
            return item.keyEquivalent.isEmpty
        }
        let mask = item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
        return item.keyEquivalent == shortcut.menuKeyEquivalent && mask == shortcut.modifierFlags
    }

    /// Sets the hosted app's preset and waits until the real menu shows it.
    func switchTo(_ preset: KeymapPreset) async throws -> Bool {
        try await MainMenuProbe.appKeymapSettings().preset = preset
        let keymap = ShortcutRegistry.keymap(for: preset)
        return await waitUntil {
            guard let items = try? await items() else {
                return false // Not built yet: keep polling.
            }
            return Self.hasKey(items.openQuickly, keymap.shortcut(for: .quickOpen))
                && Self.hasKey(items.alias, keymap.shortcut(for: .codeFontBiggerAlternate))
        }
    }

    @Test func switchingThePresetChangesTheRealMenuKeys() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        for preset in [KeymapPreset.kiteClassic, .jetBrains, .kiteClassic] {
            #expect(try await switchTo(preset), "\(preset)")
            let keymap = ShortcutRegistry.keymap(for: preset)
            let items = try await items()
            #expect(Self.hasKey(items.openQuickly, keymap.shortcut(for: .quickOpen)), "\(preset)")
            #expect(Self.hasKey(items.useSelectionForFind, keymap.shortcut(for: .useSelectionForFind)), "\(preset)")
            #expect(Self.hasKey(items.bigger, keymap.shortcut(for: .codeFontBigger)), "\(preset)")
            #expect(Self.hasKey(items.alias, keymap.shortcut(for: .codeFontBiggerAlternate)), "\(preset)")
        }
        let classic = try await items()
        #expect(classic.openQuickly.keyEquivalent == "p")
        #expect(classic.useSelectionForFind.keyEquivalent == "e")
        #expect(classic.bigger.keyEquivalent == "+")
        #expect(classic.alias.keyEquivalent == "=")
        #expect(try await switchTo(.jetBrains))
        let jetBrains = try await items()
        #expect(jetBrains.openQuickly.keyEquivalent == "o")
        #expect(jetBrains.openQuickly.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
            == [.command, .shift])
        #expect(jetBrains.useSelectionForFind.keyEquivalent.isEmpty)
        #expect(jetBrains.bigger.keyEquivalent == "=")
        #expect(jetBrains.bigger.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
            == [.control, .shift])
        #expect(jetBrains.alias.keyEquivalent.isEmpty)
        #expect(try await switchTo(original))
    }

    /// After a switch, a real key press of the new preset's Bigger key is matched and the old key is not. Without the
    /// app's own refresh (`MainMenuKeymapRefresher`) SwiftUI keeps the old key equivalents on the items until a menu
    /// is opened, and AppKit still matches the old key (measured before the refresher existed, round A1 report).
    @Test func keyPressUsesTheNewPresetAtOnce() async throws {
        let settings = try await MainMenuProbe.appKeymapSettings()
        let original = settings.preset
        #expect(try await switchTo(.jetBrains))
        let mainMenu = try #require(NSApp.mainMenu)
        settings.preset = .kiteClassic
        let classicBigger = try #require(settings.keymap.shortcut(for: .codeFontBigger))
        let jetBrainsBigger = try #require(ShortcutRegistry.keymap(for: .jetBrains).shortcut(for: .codeFontBigger))
        func biggerItem() -> NSMenuItem? {
            MainMenuProbe.items(in: mainMenu).first {
                $0.title == String(localized: "menu.view.bigger") && $0.identifier != CodeFontBiggerAlias.identifier
            }
        }
        #expect(await waitUntil { biggerItem().map { Self.hasKey($0, classicBigger) } ?? false })
        // The refresher has put the new key on the item. Read it once no further SwiftUI update is pending, so the
        // search below cannot replace the swapped item (`MainMenuProbe.upToDateItem(for:)`).
        let bigger = try MainMenuProbe.upToDateItem(for: classicBigger)
        #expect(bigger.title == String(localized: "menu.view.bigger"))
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: bigger)
        defer { restore() }

        #expect(try !mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: jetBrainsBigger)))
        #expect(try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: classicBigger)))
        #expect(recorder.calls == 1)
        restore()
        #expect(try await switchTo(original))
    }

    /// Kite classic: every real ⌘= key-down through `NSApp.sendEvent` runs the alias, with no waiting for the alias
    /// between presses (one main-queue turn, as between typed keys). SwiftUI rebuilds the View menu during the key
    /// search when an update is pending (key events leave one) and drops foreign items; the alias must be back before
    /// AppKit compares key equivalents, not after the event (fix round A1-2: 5 or 6 calls of 8 before the fix, in 11
    /// of 11 runs). Bigger (⌘+) still works afterwards, and JetBrains gives the alias no key (its ⌘= is View > Unfold).
    @Test func everyClassicCommandEqualsPressRunsTheAlias() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        #expect(try await switchTo(.kiteClassic))
        let classic = ShortcutRegistry.keymap(for: .kiteClassic)
        let alternate = try #require(classic.shortcut(for: .codeFontBiggerAlternate))
        let recorder = MenuActionRecorder()
        let alias = try await MainMenuProbe.biggerAliasItem()
        let restore = recorder.swap(into: alias)
        for _ in 0 ..< Self.aliasPressCount {
            try NSApp.sendEvent(RealKeyEvent.keyDown(for: alternate))
            await Self.oneMainQueueTurn()
        }
        restore()
        #expect(recorder.calls == Self.aliasPressCount)

        let bigger = try MainMenuProbe.upToDateItem(for: #require(classic.shortcut(for: .codeFontBigger)))
        let biggerRecorder = MenuActionRecorder()
        let restoreBigger = biggerRecorder.swap(into: bigger)
        try NSApp.sendEvent(RealKeyEvent.keyDown(for: #require(classic.shortcut(for: .codeFontBigger))))
        restoreBigger()
        #expect(biggerRecorder.calls == 1)

        #expect(try await switchTo(.jetBrains))
        #expect(ShortcutRegistry.keymap(for: .jetBrains).shortcut(for: .codeFontBiggerAlternate) == nil)
        // JetBrains: the alias has no key; ⌘= is View > Unfold there (IntelliJ's Expand, step 44 item 5).
        let unfold = String(localized: "editor.menu.unfold", table: "Editor")
        #expect(try await MainMenuProbe.items(for: alternate).map(\.title) == [unfold], "JetBrains: ⌘= is Unfold only")
        #expect(try await switchTo(original))
    }

    /// Alias key presses in `everyClassicCommandEqualsPressRunsTheAlias` and the ⌘9 test (the A1-1 measurement used
    /// 8).
    static let aliasPressCount = 8

    /// Lets the main queue run what it has queued once (no timed wait, no condition polled).
    static func oneMainQueueTurn() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    /// In each preset, no two items of the real main menu (hidden alias items included) share a key equivalent. The
    /// documented ⌘⌫ pair is not two menu items: Delete Line is an editor key command, so no exception is needed. The
    /// nine Go to Project items (⌥⌘1…⌥⌘9, project rail) are checked to be in the menu with the preset's keys.
    @Test(arguments: KeymapPreset.allCases)
    func noTwoMenuItemsShareAKeyEquivalent(preset: KeymapPreset) async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        #expect(try await switchTo(preset))
        // The Services menu lists other apps' services (machine state), not Kite's items.
        let services = NSApp.servicesMenu.map(MainMenuProbe.items(in:)) ?? []
        let keyed = try await MainMenuProbe.allItems().filter { item in
            !item.keyEquivalent.isEmpty && !services.contains { $0 === item }
        }
        let groups = Dictionary(grouping: keyed) { item in
            // An upper-case key equivalent means Shift (AppKit's convention).
            var mask = item.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
            if item.keyEquivalent != item.keyEquivalent.lowercased() {
                mask.insert(.shift)
            }
            return "\(item.keyEquivalent.lowercased())|\(mask.rawValue)"
        }
        let shared = groups.filter { $0.value.count > 1 }.mapValues { $0.map(\.title) }
        #expect(shared.isEmpty, "\(preset): \(shared)")
        #expect(keyed.count > 20, "the menu is built: \(keyed.count) keyed items")
        // The project rail's Window > Go to Project 1…9 items are among them, with this preset's ⌥⌘1…⌥⌘9.
        let keymap = ShortcutRegistry.keymap(for: preset)
        for action in ShortcutAction.goToProjectActions {
            #expect(keyed.contains { Self.hasKey($0, keymap.shortcut(for: action)) }, "\(preset): \(action)")
        }
        #expect(try await switchTo(original))
    }
}
