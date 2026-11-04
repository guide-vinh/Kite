import AppKit
@testable import Kite
import Testing

/// The hidden ⌘9 item (JetBrains' second Changes key) on hand-built menus: it sits after the Changes item found by
/// the current preset's key, carries ⌘9 only in JetBrains, runs the Changes item itself, is enabled exactly when that
/// item is (also in a submenu that does not auto-enable, like SwiftUI's Tool Windows), and comes back at once when a
/// rebuild adds Changes again (the `HiddenMenuAlias` mechanism shared with the ⌘= alias).
@MainActor
struct ChangesToolWindowAliasTests {
    private struct Menus {
        let main: NSMenu
        let toolWindows: NSMenu
        let changes: NSMenuItem
        let recorder: MenuActionRecorder
    }

    /// A main menu > View > Tool Windows submenu (not auto-enabling) holding Files and Changes with `changesKey`.
    private static func menus(changesKey: String) -> Menus {
        let main = NSMenu()
        let view = NSMenu()
        let toolWindows = NSMenu()
        toolWindows.autoenablesItems = false
        let recorder = MenuActionRecorder()
        toolWindows.addItem(NSMenuItem(title: "Files", action: nil, keyEquivalent: "1"))
        let changes = NSMenuItem(
            title: "Changes", action: #selector(MenuActionRecorder.record(_:)), keyEquivalent: changesKey
        )
        changes.target = recorder
        toolWindows.addItem(changes)
        let toolWindowsItem = NSMenuItem(title: "Tool Windows", action: nil, keyEquivalent: "")
        toolWindowsItem.submenu = toolWindows
        view.addItem(toolWindowsItem)
        let viewItem = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        viewItem.submenu = view
        main.addItem(viewItem)
        return Menus(main: main, toolWindows: toolWindows, changes: changes, recorder: recorder)
    }

    private static let commandNine = ShortcutRegistry.keymap(for: .jetBrains)
        .shortcut(for: .showChangesToolWindowAlternate)

    private static func alias(_ preset: KeymapPreset, mainMenu: NSMenu) -> ChangesToolWindowAlias {
        let store = FakeSettingsStore()
        store.set(preset, for: AppSettings.keymapPreset)
        return ChangesToolWindowAlias(keymapSettings: KeymapSettingsViewModel(store: store), mainMenu: { mainMenu })
    }

    @Test func jetBrainsAliasCarriesCommandNineAfterChangesAndRunsIt() throws {
        let menus = Self.menus(changesKey: "0")
        let alias = Self.alias(.jetBrains, mainMenu: menus.main)
        #expect(alias.install(in: menus.main))
        #expect(menus.toolWindows.index(of: alias.item) == menus.toolWindows.index(of: menus.changes) + 1)
        #expect(alias.item.isHidden && alias.item.allowsKeyEquivalentWhenHidden)
        #expect(alias.item.keyEquivalent == "9")
        #expect(alias.item.keyEquivalentModifierMask == .command)

        let shortcut = try #require(Self.commandNine)
        #expect(try menus.main.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
        #expect(menus.recorder.calls == 1, "⌘9 ran the Changes item")
    }

    @Test func aliasIsEnabledExactlyWhenChangesIs() {
        let menus = Self.menus(changesKey: "0")
        let alias = Self.alias(.jetBrains, mainMenu: menus.main)
        menus.changes.isEnabled = false
        #expect(alias.install(in: menus.main))
        #expect(!alias.item.isEnabled, "a menu that does not auto-enable gets the state set")
        #expect(!alias.validateMenuItem(alias.item))
        alias.showChanges(nil)
        #expect(menus.recorder.calls == 0, "a disabled Changes item is not run")
        menus.changes.isEnabled = true
        alias.install(in: menus.main) // Every app update.
        #expect(alias.item.isEnabled)
        alias.showChanges(nil)
        #expect(menus.recorder.calls == 1)
    }

    /// Kite classic: Changes is ⌘2 and the alias has no key (its action is unbound there).
    @Test func classicAliasHasNoKey() {
        let menus = Self.menus(changesKey: "2")
        let alias = Self.alias(.kiteClassic, mainMenu: menus.main)
        #expect(alias.install(in: menus.main))
        #expect(alias.item.keyEquivalent.isEmpty)
        #expect(menus.toolWindows.index(of: alias.item) == 2)
    }

    @Test func aliasReturnsSynchronouslyWhenARebuildAddsChanges() throws {
        let menus = Self.menus(changesKey: "0")
        let alias = Self.alias(.jetBrains, mainMenu: menus.main)
        #expect(alias.install(in: menus.main))
        menus.toolWindows.removeAllItems()
        for (index, (title, key)) in [("Files", "1"), ("Changes", "0"), ("Search", "3")].enumerated() {
            let rebuilt = NSMenuItem(title: title, action: nil, keyEquivalent: key)
            menus.toolWindows.insertItem(rebuilt, at: index)
            alias.menu(menus.toolWindows, didAddItemAt: index, mainMenu: menus.main)
        }
        // Appended once Changes is back; SwiftUI's later inserts keep their order before it.
        #expect(menus.toolWindows.items.map { $0 === alias.item ? "alias" : $0.title } == [
            "Files", "Changes", "Search", "alias",
        ])
        let shortcut = try #require(Self.commandNine)
        #expect(alias.item.keyEquivalent == shortcut.menuKeyEquivalent)
    }
}
