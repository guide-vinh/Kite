import AppKit
@testable import Kite
import Testing

/// Search Everywhere's actions from a main menu: what is listed and skipped (by identifier for the hidden aliases),
/// keys and enabled state, and running an entry after its item was replaced. Hand-built menus, then the hosted app's
/// real main menu through the composition root's provider.
@MainActor
struct MainMenuActionProviderTests {
    private static let aliasIdentifier = NSUserInterfaceItemIdentifier("test.alias")

    /// File: Open (⌘O, recorder) | a separator | Recent ▸ Clear | an item with the alias identifier (visible) | a
    /// hidden item | Go to File (skipped by title); Window: Minimize | a window-list item; App: Services ▸ Service.
    @MainActor
    private struct Fixture {
        let mainMenu = NSMenu(title: "Main")
        let services = NSMenu(title: "Services")
        let open = MenuActionRecorder()
        let clear = MenuActionRecorder()
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)

        init() {
            window.isReleasedWhenClosed = false
            let app = submenu("App", in: mainMenu)
            let servicesItem = app.addItem(withTitle: "Services", action: nil, keyEquivalent: "")
            servicesItem.submenu = services
            services.addItem(withTitle: "Service", action: #selector(MenuActionRecorder.record(_:)), keyEquivalent: "")
            let file = submenu("File", in: mainMenu)
            add("Open…", key: "o", to: file, target: open)
            file.addItem(.separator())
            let recent = submenu("Recent", in: file)
            add("Clear", key: "", to: recent, target: clear)
            add("Alias", key: "9", to: file, target: open).identifier = MainMenuActionProviderTests.aliasIdentifier
            add("Hidden", key: "h", to: file, target: open).isHidden = true
            add("Go to File", key: "o", mask: [.command, .shift], to: file, target: open)
            let windowMenu = submenu("Window", in: mainMenu)
            add("Minimize", key: "m", to: windowMenu, target: open)
            let listed = windowMenu.addItem(
                withTitle: "Project", action: #selector(NSWindow.makeKeyAndOrderFront(_:)), keyEquivalent: ""
            )
            listed.target = window
        }

        var provider: MainMenuActionProvider {
            let (mainMenu, services) = (mainMenu, services)
            return MainMenuActionProvider(
                mainMenu: { mainMenu }, servicesMenu: { services },
                skippedIdentifiers: [MainMenuActionProviderTests.aliasIdentifier], skippedTitles: { ["Go to File"] }
            )
        }

        private func submenu(_ title: String, in menu: NSMenu) -> NSMenu {
            let child = NSMenu(title: title)
            menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = child
            return child
        }

        @discardableResult
        private func add(
            _ title: String, key: String, mask: NSEvent.ModifierFlags = .command, to menu: NSMenu,
            target: MenuActionRecorder
        ) -> NSMenuItem {
            let item = menu.addItem(
                withTitle: title,
                action: #selector(MenuActionRecorder.record(_:)),
                keyEquivalent: key
            )
            item.keyEquivalentModifierMask = mask
            item.target = target
            return item
        }
    }

    @Test func listsActionsWithPathsAndKeysAndSkipsTheRest() {
        let fixture = Fixture()
        let entries = fixture.provider.actions()
        #expect(entries.map(\.path) == [["File", "Open…"], ["File", "Recent", "Clear"], ["Window", "Minimize"]])
        #expect(entries.map(\.shortcutText) == ["⌘O", nil, "⌘M"])
        let allEnabled = entries.allSatisfy(\.isEnabled)
        #expect(allEnabled)
        #expect(entries.map(\.menuTitle) == ["File", "Recent", "Window"])
    }

    @Test func aDisabledItemIsListedDisabledAndDoesNotRun() throws {
        let fixture = Fixture()
        let file = try #require(fixture.mainMenu.item(withTitle: "File")?.submenu)
        file.autoenablesItems = false
        try #require(file.item(withTitle: "Open…")).isEnabled = false
        let open = try #require(fixture.provider.actions().first)
        #expect(!open.isEnabled)
        #expect(!fixture.provider.perform(open))
        #expect(fixture.open.calls == 0)
    }

    @Test func runningFindsTheItemAgainWhenItWasReplaced() throws {
        let fixture = Fixture()
        let entries = fixture.provider.actions()
        let clear = try #require(entries.first { $0.title == "Clear" })
        let recent = try #require(fixture.mainMenu.item(withTitle: "File")?.submenu?.item(withTitle: "Recent")?.submenu)
        recent.removeAllItems()
        let replacement = MenuActionRecorder()
        let item = recent.addItem(
            withTitle: "Clear",
            action: #selector(MenuActionRecorder.record(_:)),
            keyEquivalent: ""
        )
        item.target = replacement
        #expect(fixture.provider.perform(clear))
        #expect(replacement.calls == 1, "the new item ran")
        #expect(fixture.clear.calls == 0, "not the detached one")
        recent.removeAllItems()
        #expect(!fixture.provider.perform(clear), "gone: nothing runs")
    }

    @Test func menuKeysReadAsMenusShowThem() {
        #expect(Shortcut(menuKey: "Z", modifierMask: .command)?.displayText() == "⇧⌘Z")
        #expect(Shortcut(menuKey: "\u{08}", modifierMask: .command)?.displayText() == "⌘⌫")
        #expect(Shortcut(menuKey: "\u{F70F}", modifierMask: .option)?.displayText() == "⌥F12")
        #expect(Shortcut(menuKey: "=", modifierMask: [.control, .shift])?.displayText() == "⌃⇧=")
        #expect(Shortcut(menuKey: "", modifierMask: .command) == nil)
    }

    /// The app's own provider (`AppEnvironment.searchEverywhere`) over the hosted app's real main menu: menu actions
    /// with their current keys; not the hidden aliases (⌘=, ⌘9: by identifier), not Search Everywhere's own items, not
    /// the Services menu, no separators or hidden items.
    @Test func theAppsProviderListsTheRealMenu() async throws {
        _ = try await MainMenuProbe.allItems() // Waits until SwiftUI built the menu.
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let entries = environment.searchEverywhere.actions.actions()
        // Read after the provider updated the menus (an update can replace SwiftUI's items).
        let all = try await MainMenuProbe.allItems()
        let keymap = try await MainMenuProbe.appKeymap()
        let findTitle = String(localized: "editor.menu.find", table: "Editor")
        let find = try #require(entries.first { $0.title == findTitle })
        #expect(find.shortcutText == keymap.shortcut(for: .find)?.displayText())
        #expect(find.menuTitle == all.first { $0.title == findTitle }?.menu?.title, "listed under its real menu")
        let bigger = String(localized: "menu.view.bigger")
        #expect(entries.filter { $0.title == bigger }.count == 1, "Bigger once: its ⌘= alias is skipped")
        #expect(all.contains { $0.identifier == CodeFontBiggerAlias.identifier })
        let changes = ToolWindow.changes.title()
        #expect(entries.filter { $0.title == changes }.count == 1, "Changes once: its ⌘9 alias is skipped")
        let own = SearchCommands.searchEverywhereItemTitles()
        #expect(own.count == 2)
        #expect(!entries.contains { own.contains($0.title) })
        #expect(all.contains { own.contains($0.title) }, "the items exist in the menu")
        let services = NSApp.servicesMenu.map(MainMenuProbe.items(in:)) ?? []
        #expect(!entries.contains { entry in services.contains { $0.title == entry.title && !$0.title.isEmpty } })
        #expect(!entries.contains { $0.title.isEmpty })
        let hiddenTitles = Set(all.filter(\.isHidden).map(\.title))
            .subtracting(all.filter { !$0.isHidden }.map(\.title))
        #expect(!entries.contains { hiddenTitles.contains($0.title) }, "hidden-only items are not listed")
        #expect(entries.count > 20)
    }
}
