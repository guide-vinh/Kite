import AppKit
import Observation

/// A second key for a menu command: SwiftUI gives a menu item one key equivalent, so a hidden AppKit item with
/// `allowsKeyEquivalentWhenHidden` is put right after the SwiftUI item of the `primary` action and carries the
/// `alternate` action's key from the current keymap (no key equivalent where it is unbound). AppKit matches key
/// equivalents of hidden items like visible ones, so the key reaches the alias's action through the main menu
/// (before the focused view, which never sees it) while the menu shows only the primary item with its own key.
/// Subclasses give the action and its enabled state (`CodeFontBiggerAlias` ⌘=, `ChangesToolWindowAlias` ⌘9).
///
/// SwiftUI rebuilds its menus (when commands re-render, and inside `menuNeedsUpdate`, which AppKit also sends during a
/// key-equivalent search), removing all items, foreign ones too, and inserting its own. So the app delegate offers
/// every added item to `menu(_:didAddItemAt:mainMenu:)` synchronously (the alias follows the primary item back before
/// AppKit compares that menu's keys: round A1-2) and calls `install(in:)` on every app update (a no-op while the alias
/// is in place). It re-reads its key whenever the preset changes.
@MainActor
class HiddenMenuAlias: NSObject, NSMenuItemValidation {
    let item: NSMenuItem
    /// The app's keymap, which decides the alias's key and finds the primary item by its key.
    let keymapSettings: KeymapSettingsViewModel
    private let primary: ShortcutAction
    private let alternate: ShortcutAction

    /// `action` is a selector of the subclass (the item's target is the alias itself).
    init(
        identifier: NSUserInterfaceItemIdentifier,
        title: String,
        primary: ShortcutAction,
        alternate: ShortcutAction,
        action: Selector,
        keymapSettings: KeymapSettingsViewModel
    ) {
        self.primary = primary
        self.alternate = alternate
        self.keymapSettings = keymapSettings
        item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        super.init()
        item.isHidden = true
        item.allowsKeyEquivalentWhenHidden = true
        item.identifier = identifier
        item.target = self
        applyShortcut()
        observeKeymap()
    }

    /// Whether the alias's action may run now (its menu validation); subclasses override it.
    func isAliasEnabled() -> Bool {
        true
    }

    /// Puts the alias right after the primary item of `mainMenu`, with the current keymap's key. Returns whether it
    /// is in place (`false` while SwiftUI has not built that menu yet).
    @discardableResult
    func install(in mainMenu: NSMenu?) -> Bool {
        applyShortcut()
        defer { applyEnabledState() }
        guard let mainMenu else {
            return false
        }
        if isInPlace(in: mainMenu) {
            return true // The cheap check that runs on every app update.
        }
        guard let primaryItem = primaryItem(in: mainMenu), let menu = primaryItem.menu else {
            return false
        }
        item.menu?.removeItem(item)
        menu.insertItem(item, at: menu.index(of: primaryItem) + 1)
        return true
    }

    /// Called synchronously when `menu` got an item at `index` (`NSMenu.didAddItemNotification`). When SwiftUI inserts
    /// the primary item into a menu without the alias, the alias is appended at once, so it is back before AppKit
    /// compares that menu's key equivalents and the same key press finds it. It goes to the end: SwiftUI's following
    /// inserts land before it, so SwiftUI's items keep their order and indices; the next `install(in:)` (app update)
    /// moves it next to the primary item again. Only menus of `mainMenu` count (a test's or a context menu's item with
    /// the primary key does not take the alias).
    func menu(_ menu: NSMenu, didAddItemAt index: Int, mainMenu: NSMenu?) {
        guard item.menu !== menu, index >= 0, index < menu.numberOfItems, isPrimary(menu.items[index]),
              let mainMenu, Self.menu(menu, isIn: mainMenu)
        else {
            return
        }
        applyShortcut()
        item.menu?.removeItem(item)
        menu.addItem(item)
        applyEnabledState()
    }

    /// The SwiftUI item of the primary action: the one with its key equivalent in the current keymap.
    func primaryItem(in menu: NSMenu) -> NSMenuItem? {
        for candidate in menu.items {
            if isPrimary(candidate) {
                return candidate
            }
            if let submenu = candidate.submenu, let found = primaryItem(in: submenu) {
                return found
            }
        }
        return nil
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem === item ? isAliasEnabled() : true
    }

    /// In a menu that does not auto-enable its items (SwiftUI's submenus, e.g. View > Tool Windows), AppKit never asks
    /// the item's target to validate it, so this does what auto-enabling would (on install, on every app update and
    /// when the alias follows a rebuilt menu): it asks the target (the alias itself: `validateMenuItem(_:)`).
    private func applyEnabledState() {
        guard let menu = item.menu, !menu.autoenablesItems else {
            return
        }
        let isEnabled = (item.target as? any NSMenuItemValidation)?.validateMenuItem(item) ?? true
        if item.isEnabled != isEnabled {
            item.isEnabled = isEnabled
        }
    }

    /// Re-applies the key as soon as the preset changes (not only on the next app update).
    private func observeKeymap() {
        withObservationTracking {
            _ = keymapSettings.keymap
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.applyShortcut()
                self?.observeKeymap()
            }
        }
    }

    /// Sets the item's key equivalent from the current keymap (none when unbound); a no-op when unchanged.
    private func applyShortcut() {
        let shortcut = keymapSettings.keymap.shortcut(for: alternate)
        let key = shortcut?.menuKeyEquivalent ?? ""
        let mask = shortcut?.modifierFlags ?? []
        if item.keyEquivalent != key {
            item.keyEquivalent = key
        }
        if item.keyEquivalentModifierMask != mask {
            item.keyEquivalentModifierMask = mask
        }
    }

    /// The alias still follows a primary item in a menu that is attached to `mainMenu`.
    private func isInPlace(in mainMenu: NSMenu) -> Bool {
        guard let menu = item.menu else {
            return false
        }
        let index = menu.index(of: item)
        guard index > 0, isPrimary(menu.items[index - 1]) else {
            return false
        }
        return Self.menu(menu, isIn: mainMenu)
    }

    /// `menu` is `mainMenu` or one of its submenus, at any depth.
    private static func menu(_ menu: NSMenu, isIn mainMenu: NSMenu) -> Bool {
        var current: NSMenu? = menu
        while let candidate = current {
            if candidate === mainMenu {
                return true
            }
            current = candidate.supermenu
        }
        return false
    }

    private func isPrimary(_ candidate: NSMenuItem) -> Bool {
        guard candidate !== item, let shortcut = keymapSettings.keymap.shortcut(for: primary) else {
            return false
        }
        let mask = candidate.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
        return candidate.keyEquivalent == shortcut.menuKeyEquivalent && mask == shortcut.modifierFlags
    }
}
