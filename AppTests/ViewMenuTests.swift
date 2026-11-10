import AppKit
@testable import Kite
import Testing

/// View > Bigger, Smaller and Actual Size, and Bigger's second key through the hidden alias: unique in each preset
/// and in the hosted app's real main menu (with the hosted app's current keymap), all in one menu, and real key events
/// of the current keys reach the items through `NSApp.mainMenu.performKeyEquivalent`.
@MainActor
struct ViewMenuTests {
    private static let zoomActions: [ShortcutAction] = [
        .codeFontBigger, .codeFontBiggerAlternate, .codeFontSmaller, .codeFontActualSize,
    ]

    /// Each zoom key (where bound) is used by exactly one action of its preset.
    @Test(arguments: KeymapPreset.allCases)
    func zoomShortcutsAreUniqueInEachPreset(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for action in Self.zoomActions {
            guard let shortcut = keymap.shortcut(for: action) else {
                #expect(preset == .jetBrains && action == .codeFontBiggerAlternate, "\(action) unbound")
                continue
            }
            #expect(keymap.bindings.filter { $0.shortcut == shortcut }.map(\.action) == [action])
        }
    }

    /// Exactly one item per zoom key of the hosted app's keymap in the real main menu, titled from the string catalog,
    /// in one menu.
    @Test func eachZoomKeyHasExactlyOneMenuItem() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let bigger = try await MainMenuProbe.items(for: #require(keymap.shortcut(for: .codeFontBigger)))
        let smaller = try await MainMenuProbe.items(for: #require(keymap.shortcut(for: .codeFontSmaller)))
        let actualSize = try await MainMenuProbe.items(for: #require(keymap.shortcut(for: .codeFontActualSize)))
        #expect(bigger.count == 1)
        #expect(smaller.count == 1)
        #expect(actualSize.count == 1, "Actual Size items: \(actualSize.map(\.title))")
        #expect(bigger.first?.title == String(localized: "menu.view.bigger"))
        #expect(smaller.first?.title == String(localized: "menu.view.smaller"))
        #expect(actualSize.first?.title == String(localized: "menu.view.actualSize"))
        let menu = try #require(bigger.first?.menu)
        #expect(smaller.first?.menu === menu)
        #expect(actualSize.first?.menu === menu)
        let alias = try await MainMenuProbe.biggerAliasItem()
        #expect(alias.menu === menu)
        if let alternate = keymap.shortcut(for: .codeFontBiggerAlternate) {
            #expect(try await MainMenuProbe.items(for: alternate) == [alias])
        } else {
            #expect(alias.keyEquivalent.isEmpty, "unbound in \(keymap.preset): no key equivalent")
        }
    }

    /// The alias is hidden right after Bigger, still matched as a key equivalent while hidden.
    @Test func aliasIsHiddenAfterBigger() async throws {
        let keymap = try await MainMenuProbe.appKeymap()
        let alias = try await MainMenuProbe.biggerAliasItem()
        #expect(alias.isHidden)
        #expect(alias.allowsKeyEquivalentWhenHidden)
        let menu = try #require(alias.menu)
        let index = menu.index(of: alias)
        #expect(index > 0)
        let bigger = try #require(keymap.shortcut(for: .codeFontBigger))
        #expect(menu.items[index - 1].keyEquivalent == bigger.menuKeyEquivalent)
    }

    /// Kite classic's ⌘= key-down offered to a main menu (as AppKit does before the focused view sees it) is handled
    /// by the alias item installed after a Bigger item, which runs Bigger: the code font gets bigger.
    @Test func classicCommandEqualsReachesTheAliasThroughAMainMenu() throws {
        let store = FakeSettingsStore()
        store.set(KeymapPreset.kiteClassic, for: AppSettings.keymapPreset)
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let (mainMenu, view) = Self.menuWithBigger(key: "+", modifiers: .command)
        let bigger = CodeFontZoomItemTarget(appearance: settings)
        bigger.swap(into: view.items[0])
        let alias = Self.alias(store, mainMenu: mainMenu)
        #expect(alias.install(in: mainMenu))
        let shortcut = try #require(ShortcutRegistry.keymap(for: .kiteClassic).shortcut(for: .codeFontBiggerAlternate))

        #expect(try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        #expect(settings.terminalFontSize == Layout.terminalDefaultFontSize + Limits.codeFontZoomStep)
    }

    /// The hosted app's Bigger key, typed as on the keyboard (⌃⇧= in JetBrains, ⌘+ = Shift-= in Kite classic),
    /// reaches the SwiftUI Bigger item through the main menu (its target is swapped for a recorder during the event).
    /// An update of the View menu left pending by earlier hosted tests (a preset switch, `NSApp.sendEvent`) would make
    /// SwiftUI replace the items during the search, so the item is read once nothing is pending
    /// (`MainMenuProbe.upToDateItem(for:)`): the swapped item is the one AppKit matches.
    @Test func biggerKeyReachesBiggerThroughTheMainMenu() async throws {
        let shortcut = try await #require(MainMenuProbe.appKeymap().shortcut(for: .codeFontBigger))
        #expect(try await MainMenuProbe.items(for: shortcut).count == 1)
        let mainMenu = try #require(NSApp.mainMenu)
        let bigger = try MainMenuProbe.upToDateItem(for: shortcut)
        #expect(bigger.title == String(localized: "menu.view.bigger"))
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: bigger)
        defer { restore() }

        #expect(try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        #expect(recorder.calls == 1)
    }

    /// The alias's own action runs the Bigger item (so it changes the sizes Bigger changes for the focus: here both,
    /// then the terminal only), and it is enabled exactly when Bigger is (disabled without one).
    @Test func aliasActionRunsBigger() {
        let store = FakeSettingsStore()
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let (mainMenu, view) = Self.menuWithBigger(key: "=", modifiers: [.control, .shift])
        let alias = Self.alias(store, mainMenu: mainMenu)
        let both = CodeFontZoomItemTarget(appearance: settings)
        both.swap(into: view.items[0])
        #expect(alias.validateMenuItem(alias.item))
        alias.makeCodeFontBigger(nil)
        #expect(both.calls == 1)
        #expect(settings.terminalFontSize == Layout.terminalDefaultFontSize + Limits.codeFontZoomStep)
        #expect(settings.editorFontSize == Layout.editorDefaultFontSize + Limits.codeFontZoomStep)

        let terminalOnly = CodeFontZoomItemTarget(appearance: settings, target: { .terminal })
        terminalOnly.swap(into: view.items[0])
        alias.makeCodeFontBigger(nil)
        #expect(terminalOnly.calls == 1)
        #expect(settings.terminalFontSize == Layout.terminalDefaultFontSize + 2 * Limits.codeFontZoomStep)
        #expect(settings.editorFontSize == Layout.editorDefaultFontSize + Limits.codeFontZoomStep)

        view.items[0].isEnabled = false
        #expect(!alias.validateMenuItem(alias.item))
        let orphan = Self.alias(store, mainMenu: NSMenu())
        #expect(!orphan.validateMenuItem(orphan.item), "no Bigger item: disabled")
    }

    /// Installing puts the alias right after Bigger once; installing again (every app update) changes nothing, and a
    /// rebuilt menu gets it back. Bigger is found by the current preset's key (JetBrains: ⌃⇧=).
    @Test func installIsIdempotentAndSurvivesARebuiltMenu() {
        let store = FakeSettingsStore()
        let (mainMenu, view) = Self.menuWithBigger(key: "=", modifiers: [.control, .shift])
        let alias = Self.alias(store, mainMenu: mainMenu)
        #expect(alias.install(in: mainMenu))
        #expect(alias.install(in: mainMenu))
        #expect(view.items.count == 3)
        #expect(view.index(of: alias.item) == 1)

        let (rebuilt, rebuiltView) = Self.menuWithBigger(key: "=", modifiers: [.control, .shift])
        #expect(alias.install(in: rebuilt))
        #expect(rebuiltView.index(of: alias.item) == 1)
        #expect(!view.items.contains(alias.item))
        #expect(!alias.install(in: NSMenu()), "no Bigger item: nothing to attach to")
    }

    /// A SwiftUI-style rebuild during a key search: all items go (the alias too), then SwiftUI inserts its items at
    /// its own indices. When Bigger is inserted the alias is appended at once, so SwiftUI's following inserts stay in
    /// their order and the key matches before any app update; a menu outside the main menu does not take it.
    @Test func aliasReturnsSynchronouslyWhenARebuildAddsBigger() throws {
        let store = FakeSettingsStore()
        store.set(KeymapPreset.kiteClassic, for: AppSettings.keymapPreset)
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let (mainMenu, view) = Self.menuWithBigger(key: "+", modifiers: .command)
        let alias = Self.alias(store, mainMenu: mainMenu)
        let bigger = CodeFontZoomItemTarget(appearance: settings)
        #expect(alias.install(in: mainMenu))
        view.removeAllItems()
        for (index, (title, key)) in [("Bigger", "+"), ("Smaller", "-")].enumerated() {
            let rebuilt = NSMenuItem(title: title, action: nil, keyEquivalent: key)
            rebuilt.keyEquivalentModifierMask = .command
            if index == 0 {
                bigger.swap(into: rebuilt)
            }
            view.insertItem(rebuilt, at: index)
            alias.menu(view, didAddItemAt: index, mainMenu: mainMenu)
        }
        #expect(view.items.map { $0 === alias.item ? "alias" : $0.title } == ["Bigger", "Smaller", "alias"])
        let shortcut = try #require(ShortcutRegistry.keymap(for: .kiteClassic).shortcut(for: .codeFontBiggerAlternate))
        #expect(try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        #expect(settings.terminalFontSize == Layout.terminalDefaultFontSize + Limits.codeFontZoomStep)

        let (_, detached) = Self.menuWithBigger(key: "+", modifiers: .command)
        alias.menu(detached, didAddItemAt: 0, mainMenu: mainMenu)
        #expect(alias.item.menu === view, "a Bigger item outside the main menu leaves the alias where it is")
    }

    /// The alias follows the preset: ⌘= in Kite classic, no key in JetBrains; switching re-reads it on install, and
    /// the Bigger item is then found by the new preset's key.
    @Test func aliasKeyFollowsThePreset() {
        let store = FakeSettingsStore()
        let keymap = KeymapSettingsViewModel(store: store)
        let (mainMenu, view) = Self.menuWithBigger(key: "+", modifiers: .command)
        let alias = CodeFontBiggerAlias(keymapSettings: keymap, mainMenu: { mainMenu })
        #expect(alias.item.keyEquivalent.isEmpty)
        keymap.preset = .kiteClassic
        #expect(alias.install(in: mainMenu))
        #expect(alias.item.keyEquivalent == "=")
        #expect(alias.item.keyEquivalentModifierMask == .command)
        #expect(view.index(of: alias.item) == 1)
        keymap.preset = .jetBrains
        alias.install(in: mainMenu)
        #expect(alias.item.keyEquivalent.isEmpty)
    }

    /// The alias over `store`'s keymap, finding Bigger in `mainMenu`.
    private static func alias(_ store: FakeSettingsStore, mainMenu: NSMenu) -> CodeFontBiggerAlias {
        CodeFontBiggerAlias(keymapSettings: KeymapSettingsViewModel(store: store), mainMenu: { mainMenu })
    }

    /// A main menu with a View submenu holding Bigger (with the given key) and Smaller.
    private static func menuWithBigger(key: String, modifiers: NSEvent.ModifierFlags) -> (NSMenu, NSMenu) {
        let mainMenu = NSMenu()
        let view = NSMenu()
        let bigger = NSMenuItem(title: "Bigger", action: nil, keyEquivalent: key)
        bigger.keyEquivalentModifierMask = modifiers
        view.addItem(bigger)
        view.addItem(NSMenuItem(title: "Smaller", action: nil, keyEquivalent: "-"))
        let viewItem = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        viewItem.submenu = view
        mainMenu.addItem(viewItem)
        return (mainMenu, view)
    }
}
