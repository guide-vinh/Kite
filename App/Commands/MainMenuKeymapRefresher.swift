import AppKit
import Observation

/// Brings the main menu's key equivalents up to date as soon as the keymap preset changes.
///
/// SwiftUI re-renders the menu commands with the new keymap, but applies the result to its `NSMenuItem`s only when a
/// menu updates (`NSMenuDelegate.menuNeedsUpdate`, which AppKit sends before it shows a menu). Until then AppKit
/// still matches the old preset's key equivalents (measured in the hosted app on macOS 27, round A1 report). So after
/// every preset change this sends `menuNeedsUpdate` to each top-level menu's delegate, as AppKit itself would, then
/// calls `didRefresh` (the app delegate puts the ⌘= alias back if SwiftUI rebuilt the View menu).
@MainActor
final class MainMenuKeymapRefresher {
    private let keymapSettings: KeymapSettingsViewModel
    private let mainMenu: @MainActor () -> NSMenu?
    private let didRefresh: @MainActor (NSMenu) -> Void

    init(
        keymapSettings: KeymapSettingsViewModel,
        mainMenu: @escaping @MainActor () -> NSMenu?,
        didRefresh: @escaping @MainActor (NSMenu) -> Void
    ) {
        self.keymapSettings = keymapSettings
        self.mainMenu = mainMenu
        self.didRefresh = didRefresh
        observeKeymap()
    }

    /// Asks every top-level menu of the main menu to update now.
    func refresh() {
        guard let menu = mainMenu() else {
            return // No main menu yet: SwiftUI builds it with the current keymap.
        }
        for item in menu.items {
            if let submenu = item.submenu {
                submenu.delegate?.menuNeedsUpdate?(submenu)
            }
        }
        didRefresh(menu)
    }

    /// Refreshes once after each keymap change. The change is observed before it is stored, so the refresh runs in
    /// a task, after the new keymap is in place.
    private func observeKeymap() {
        withObservationTracking {
            _ = keymapSettings.keymap
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.refresh()
                self?.observeKeymap()
            }
        }
    }
}
