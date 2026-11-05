import AppKit
@testable import Kite
import Testing

/// `MainMenuKeymapRefresher`: a preset change asks every top-level menu's delegate to update (as AppKit does before
/// showing a menu) and then calls back; without a change nothing happens.
@MainActor
struct MainMenuKeymapRefresherTests {
    private final class UpdateCounter: NSObject, NSMenuDelegate {
        private(set) var updates = 0

        func menuNeedsUpdate(_: NSMenu) {
            updates += 1
        }
    }

    @Test func presetChangeUpdatesEveryTopLevelMenuThenCallsBack() async {
        let keymap = KeymapSettingsViewModel(store: FakeSettingsStore())
        let mainMenu = NSMenu()
        let counters = [UpdateCounter(), UpdateCounter()]
        for counter in counters {
            let submenu = NSMenu()
            submenu.delegate = counter
            let item = NSMenuItem(title: "Menu", action: nil, keyEquivalent: "")
            item.submenu = submenu
            mainMenu.addItem(item)
        }
        let refreshed = CallRecorder<NSMenu>()
        let refresher = MainMenuKeymapRefresher(keymapSettings: keymap, mainMenu: { mainMenu }) { menu in
            refreshed.record(menu)
        }
        #expect(counters.map(\.updates) == [0, 0], "nothing before a change")

        keymap.preset = .kiteClassic
        #expect(await waitUntil { refreshed.count == 1 })
        #expect(counters.map(\.updates) == [1, 1])
        #expect(refreshed.values.first === mainMenu)

        keymap.preset = .jetBrains
        #expect(await waitUntil { refreshed.count == 2 }, "it keeps observing")
        #expect(counters.map(\.updates) == [2, 2])
        withExtendedLifetime(refresher) {}
    }

    @Test func withoutAMainMenuItDoesNothing() {
        let refreshed = CallRecorder<NSMenu>()
        let refresher = MainMenuKeymapRefresher(
            keymapSettings: KeymapSettingsViewModel(store: FakeSettingsStore()), mainMenu: { nil }
        ) { menu in
            refreshed.record(menu)
        }
        refresher.refresh()
        #expect(refreshed.count == 0)
    }
}
