import AppKit

/// Search Everywhere's Actions from the app's real main menu, read when the card opens.
///
/// Listed: every visible item that runs something. Skipped: separators, submenu parents (their items are listed),
/// hidden items (AppKit's alternate key items, the hidden aliases — also skipped by identifier, `skippedIdentifiers`),
/// items with a custom view, the Services menu, the system's own Edit items (Writing Tools, Start Dictation, Emoji &
/// Symbols: `SystemMenuActions`, UX2-31), the Window menu's window list and Search Everywhere's own items
/// (`skippedTitles`: Go to File and Find Action open this card). Each menu is updated first as AppKit does before it
/// shows one (`menuNeedsUpdate`, then validation), so keys and enabled states are current.
///
/// Running an entry finds its item again by title path at that moment (SwiftUI replaces its items when it updates a
/// menu, so a held `NSMenuItem` could be detached) and performs it through its menu, so it acts on the key window.
@MainActor
final class MainMenuActionProvider: MenuActionProviding {
    private let mainMenu: @MainActor () -> NSMenu?
    private let servicesMenu: @MainActor () -> NSMenu?
    private let skippedIdentifiers: Set<NSUserInterfaceItemIdentifier>
    private let skippedTitles: @MainActor () -> Set<String>

    init(
        mainMenu: @escaping @MainActor () -> NSMenu?,
        servicesMenu: @escaping @MainActor () -> NSMenu?,
        skippedIdentifiers: Set<NSUserInterfaceItemIdentifier>,
        skippedTitles: @escaping @MainActor () -> Set<String>
    ) {
        self.mainMenu = mainMenu
        self.servicesMenu = servicesMenu
        self.skippedIdentifiers = skippedIdentifiers
        self.skippedTitles = skippedTitles
    }

    func actions() -> [MenuActionEntry] {
        guard let mainMenu = mainMenu() else {
            return []
        }
        let skipped = skippedTitles()
        return mainMenu.items.flatMap { item -> [MenuActionEntry] in
            guard let submenu = item.submenu, isListed(item) else {
                return []
            }
            return entries(in: submenu, path: [item.title], skippedTitles: skipped)
        }
    }

    func perform(_ entry: MenuActionEntry) -> Bool {
        guard let (menu, index) = locate(entry.path) else {
            return false
        }
        guard menu.items[index].isEnabled else {
            return false
        }
        menu.performActionForItem(at: index)
        return true
    }

    private func entries(in menu: NSMenu, path: [String], skippedTitles: Set<String>) -> [MenuActionEntry] {
        Self.refresh(menu)
        // A nested system submenu (Writing Tools) is skipped whole; a top-level menu never is.
        if path.count > 1, SystemMenuActions.isSystemSubmenu(menu.items.map(\.action)) {
            return []
        }
        var result: [MenuActionEntry] = []
        for item in menu.items where isListed(item) && !SystemMenuActions.isSystemItem(item.action) {
            let itemPath = path + [item.title]
            if let submenu = item.submenu {
                if submenu !== servicesMenu() {
                    result += entries(in: submenu, path: itemPath, skippedTitles: skippedTitles)
                }
            } else if !skippedTitles.contains(item.title) {
                let shortcut = Shortcut(menuKey: item.keyEquivalent, modifierMask: item.keyEquivalentModifierMask)
                result.append(MenuActionEntry(
                    path: itemPath, shortcutText: shortcut?.displayText(), isEnabled: item.isEnabled
                ))
            }
        }
        return result
    }

    /// The menu holding the item at `path` and its index, each menu on the way updated first.
    private func locate(_ path: [String]) -> (NSMenu, Int)? {
        guard var menu = mainMenu(), !path.isEmpty else {
            return nil
        }
        for (depth, title) in path.enumerated() {
            if depth > 0 {
                Self.refresh(menu)
            }
            guard let index = menu.items.firstIndex(where: { $0.title == title && isListed($0) }) else {
                return nil
            }
            guard depth < path.count - 1 else {
                return (menu, index)
            }
            guard let submenu = menu.items[index].submenu else {
                return nil
            }
            menu = submenu
        }
        return nil
    }

    private func isListed(_ item: NSMenuItem) -> Bool {
        guard !item.isSeparatorItem, !item.isHidden, !item.title.isEmpty, item.view == nil else {
            return false
        }
        if let identifier = item.identifier, skippedIdentifiers.contains(identifier) {
            return false
        }
        return !(item.target is NSWindow) && item.action != #selector(NSWindow.makeKeyAndOrderFront(_:))
    }

    /// What AppKit does before it shows `menu`: its delegate (SwiftUI) brings the items up to date, then the items of
    /// an auto-enabling menu are validated.
    private static func refresh(_ menu: NSMenu) {
        menu.delegate?.menuNeedsUpdate?(menu)
        menu.update()
    }
}
