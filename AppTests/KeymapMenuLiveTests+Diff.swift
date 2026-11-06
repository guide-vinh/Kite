import AppKit
@testable import Kite
import Testing

/// ⌘W, ⌘F and ⌘C as real key events reach their real menu items, in this serialized suite because the others switch
/// the preset. `DiffRealEventTests` runs what those items do on a hosted diff.
extension KeymapMenuLiveTests {
    @Test(arguments: [ShortcutAction.closeTerminalTab, .find])
    func aDiffsMenuKeyReachesItsItem(action: ShortcutAction) async throws {
        let keymap = try await ShortcutRegistry.keymap(for: MainMenuProbe.appKeymapSettings().preset)
        let shortcut = try #require(keymap.shortcut(for: action))
        let item = try MainMenuProbe.upToDateItem(for: shortcut)
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: item)
        try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
        restore()
        #expect(recorder.calls == 1, "\(action)")
    }

    @Test func commandCIsTheStandardCopyItem() async throws {
        let items = try await MainMenuProbe.items(key: "c", modifiers: .command)
        #expect(items.count == 1)
        #expect(items.first?.action == #selector(NSText.copy(_:)))
    }
}
