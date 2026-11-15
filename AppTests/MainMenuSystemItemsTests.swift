import AppKit
@testable import Kite
import Testing

/// UX2-31: Search Everywhere does not list the items macOS adds to the Edit menu (Writing Tools, Start Dictation,
/// Emoji & Symbols). A hand-built menu, then the hosted app's real main menu.
@MainActor
struct MainMenuSystemItemsTests {
    /// Edit: Copy | Start Dictation… | Emoji & Symbols | Writing Tools ▸ (Show Writing Tools, Make Friendly) |
    /// Find ▸ (Find…).
    @Test func theSystemsEditItemsAreNotListed() {
        let main = NSMenu(title: "Main")
        let edit = submenu("Edit", in: main)
        let recorder = MenuActionRecorder()
        add("Copy", action: #selector(MenuActionRecorder.record(_:)), to: edit, target: recorder)
        add("Start Dictation…", action: NSSelectorFromString("startDictation:"), to: edit, target: recorder)
        add("Emoji & Symbols", action: NSSelectorFromString("orderFrontCharacterPalette:"), to: edit, target: recorder)
        let tools = submenu("Writing Tools", in: edit)
        add("Show Writing Tools", action: NSSelectorFromString("showWritingTools:"), to: tools, target: recorder)
        add("Make Friendly", action: NSSelectorFromString("makeFriendly:"), to: tools, target: recorder)
        let find = submenu("Find", in: edit)
        add("Find…", action: #selector(MenuActionRecorder.record(_:)), to: find, target: recorder)
        let provider = MainMenuActionProvider(
            mainMenu: { main }, servicesMenu: { nil }, skippedIdentifiers: [], skippedTitles: { [] }
        )
        #expect(provider.actions().map(\.path) == [["Edit", "Copy"], ["Edit", "Find", "Find…"]])
    }

    @Test func aTopLevelMenuIsNeverSkippedWhole() {
        #expect(SystemMenuActions.isSystemSubmenu([NSSelectorFromString("showWritingTools:")]))
        #expect(!SystemMenuActions.isSystemSubmenu([#selector(NSText.copy(_:)), nil]))
        let main = NSMenu(title: "Main")
        let edit = submenu("Edit", in: main)
        let recorder = MenuActionRecorder()
        add("Show Writing Tools", action: NSSelectorFromString("showWritingTools:"), to: edit, target: recorder)
        add("Copy", action: #selector(MenuActionRecorder.record(_:)), to: edit, target: recorder)
        let provider = MainMenuActionProvider(
            mainMenu: { main }, servicesMenu: { nil }, skippedIdentifiers: [], skippedTitles: { [] }
        )
        #expect(provider.actions().map(\.path) == [["Edit", "Copy"]])
    }

    /// The app's own provider over the hosted app's real menu: no Writing Tools item (titles from AppKit's own
    /// Writing Tools items), no dictation or emoji item.
    @Test func theAppsProviderSkipsTheRealSystemItems() async throws {
        _ = try await MainMenuProbe.allItems()
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let entries = environment.searchEverywhere.actions.actions()
        let all = try await MainMenuProbe.allItems()
        let system = all.filter { SystemMenuActions.isSystemItem($0.action) }.map(\.title)
        #expect(!entries.contains { system.contains($0.title) })
        if #available(macOS 15.2, *) {
            let tools = NSMenuItem.writingToolsItems.flatMap { [$0.title] + ($0.submenu?.items.map(\.title) ?? []) }
                .filter { !$0.isEmpty }
            #expect(!entries.contains { entry in entry.path.contains { tools.contains($0) } }, "\(entries.map(\.path))")
        }
        #expect(entries.count > 20)
    }

    private func submenu(_ title: String, in menu: NSMenu) -> NSMenu {
        let child = NSMenu(title: title)
        menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = child
        return child
    }

    private func add(_ title: String, action: Selector, to menu: NSMenu, target: MenuActionRecorder) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = target
    }
}
