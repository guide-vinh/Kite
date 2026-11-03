import AppKit
import Observation

/// The second View > Bigger key (Kite classic: ⌘=, as Bigger itself is ⌘+, which needs Shift on most layouts): SwiftUI
/// gives a menu item one key equivalent, so a hidden AppKit item with `allowsKeyEquivalentWhenHidden` is put right
/// after the SwiftUI Bigger item. AppKit matches menu key equivalents of hidden items like visible ones, so the key
/// reaches `makeCodeFontBigger()` through the main menu (before the focused view, which never sees it) while the menu
/// shows only Bigger with its own key.
///
/// The key comes from the current keymap (`codeFontBiggerAlternate`); in a preset where it is unbound (JetBrains) the
/// item has no key equivalent. SwiftUI may rebuild the View menu (e.g. when commands re-render), dropping foreign
/// items, so the app delegate calls `install(in:)` again on every app update; it re-reads the key and does nothing
/// else while the item is still in place.
@MainActor
final class CodeFontBiggerAlias: NSObject, NSMenuItemValidation {
    /// Identifies the alias item in the main menu (tests find it by it).
    static let identifier = NSUserInterfaceItemIdentifier("kite.view.codeFontBiggerAlias")

    let item: NSMenuItem
    /// The app's keymap, which decides the alias's key and finds the Bigger item by its key.
    let keymapSettings: KeymapSettingsViewModel
    private let appearance: AppearanceSettingsViewModel

    init(appearance: AppearanceSettingsViewModel, keymapSettings: KeymapSettingsViewModel) {
        self.appearance = appearance
        self.keymapSettings = keymapSettings
        item = NSMenuItem(
            title: String(localized: "menu.view.bigger"),
            action: #selector(makeCodeFontBigger(_:)),
            keyEquivalent: ""
        )
        super.init()
        item.isHidden = true
        item.allowsKeyEquivalentWhenHidden = true
        item.identifier = Self.identifier
        item.target = self
        applyShortcut()
        observeKeymap()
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

    /// Puts the alias right after the Bigger item of `mainMenu`, with the current keymap's key. Returns whether it
    /// is in place (`false` while SwiftUI has not built the View menu yet).
    @discardableResult
    func install(in mainMenu: NSMenu?) -> Bool {
        applyShortcut()
        guard let mainMenu else {
            return false
        }
        if isInPlace(in: mainMenu) {
            return true // The cheap check that runs on every app update.
        }
        guard let bigger = biggerItem(in: mainMenu), let menu = bigger.menu else {
            return false
        }
        item.menu?.removeItem(item)
        menu.insertItem(item, at: menu.index(of: bigger) + 1)
        return true
    }

    /// Sets the item's key equivalent from the current keymap (none when unbound); a no-op when unchanged.
    private func applyShortcut() {
        let shortcut = keymapSettings.keymap.shortcut(for: .codeFontBiggerAlternate)
        let key = shortcut?.menuKeyEquivalent ?? ""
        let mask = shortcut?.modifierFlags ?? []
        if item.keyEquivalent != key {
            item.keyEquivalent = key
        }
        if item.keyEquivalentModifierMask != mask {
            item.keyEquivalentModifierMask = mask
        }
    }

    /// The alias still follows a Bigger item in a menu that is attached to `mainMenu`.
    private func isInPlace(in mainMenu: NSMenu) -> Bool {
        guard let menu = item.menu else {
            return false
        }
        let index = menu.index(of: item)
        guard index > 0, isBigger(menu.items[index - 1]) else {
            return false
        }
        var current: NSMenu? = menu
        while let candidate = current {
            if candidate === mainMenu {
                return true
            }
            current = candidate.supermenu
        }
        return false
    }

    @objc func makeCodeFontBigger(_: Any?) {
        appearance.makeCodeFontBigger()
    }

    /// Enabled exactly when Bigger is (disabled at the max size).
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem === item ? appearance.canMakeCodeFontBigger : true
    }

    /// The SwiftUI Bigger item: the one with Bigger's key equivalent in the current keymap.
    private func biggerItem(in menu: NSMenu) -> NSMenuItem? {
        for candidate in menu.items {
            if isBigger(candidate) {
                return candidate
            }
            if let submenu = candidate.submenu, let found = biggerItem(in: submenu) {
                return found
            }
        }
        return nil
    }

    private func isBigger(_ candidate: NSMenuItem) -> Bool {
        guard candidate !== item, let shortcut = keymapSettings.keymap.shortcut(for: .codeFontBigger) else {
            return false
        }
        let mask = candidate.keyEquivalentModifierMask.intersection(.deviceIndependentFlagsMask)
        return candidate.keyEquivalent == shortcut.menuKeyEquivalent && mask == shortcut.modifierFlags
    }
}
