import AppKit
@testable import Kite
import TerminalKit
import Testing

/// T10's Option-as-Meta (`terminal.optionAsMeta`) changes how Kite's terminal encodes ⌥ keys in `keyDown` only, and
/// AppKit offers a key-down to the main menu before the first responder's `keyDown`. So with every setting (off, left,
/// right, both) and either Option key held, each global ⌥ key of the preset (JetBrains ⌥F12, ⌥⇧↑, ⌥⇧↓; Kite classic
/// ⌥⌘[ ⌥⌘] ⌥⌘F; ⌥⌘1…9 in both) still runs its main-menu item through `NSApp.sendEvent` (target swapped for a
/// recorder after `MainMenuProbe.upToDateItem(for:)`) while a Kite `TerminalGridView` made with that setting is its
/// window's first responder; the view declines each key and the shell gets no bytes. Limitation (as in
/// `KeymapKeyDispatchTests`): the test host has no key window, so the terminal half is the view's own
/// `performKeyEquivalent`.
extension KeymapMenuLiveTests {
    /// Every global (main-menu) binding of `preset` held with Option, `.globalExceptTerminal` ones included (step 50
    /// A7 moved ⌥⇧↑ / ⌥⇧↓ there; still main-menu keys).
    private static func optionMenuShortcuts(_ preset: KeymapPreset) -> [Shortcut] {
        ShortcutRegistry.keymap(for: preset).bindings
            .filter { [.global, .globalExceptTerminal].contains($0.context) && $0.shortcut.modifiers.contains(.option) }
            .map(\.shortcut)
    }

    @Test func optionKeysReachTheMenuWithTheGridFocusedForEveryOptionAsMeta() async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        #expect(Self.optionMenuShortcuts(.jetBrains).map { $0.displayText() }.contains("⌥F12"))
        for preset in [KeymapPreset.jetBrains, .kiteClassic] {
            #expect(try await switchTo(preset), "\(preset)")
            let shortcuts = Self.optionMenuShortcuts(preset)
            #expect(shortcuts.count >= ShortcutAction.goToProjectActions.count + 2, "\(preset)")
            for optionAsMeta in KiteOptionAsMeta.allCases {
                let terminal = try HostedEngineTerminal(engine: .kite, optionAsMeta: optionAsMeta)
                defer { terminal.window.close() }
                for shortcut in shortcuts {
                    try Self.expectMenuRuns(shortcut, terminal: terminal, label: "\(preset) \(optionAsMeta)")
                }
                #expect(terminal.sentBytes.isEmpty, "\(preset) \(optionAsMeta): \(terminal.sentBytes)")
            }
        }
        #expect(try await switchTo(original))
    }

    /// Each Option side's real key-down of `shortcut` runs its menu item once, and `terminal`'s view declines it.
    private static func expectMenuRuns(_ shortcut: Shortcut, terminal: HostedEngineTerminal, label: String) throws {
        for event in try OptionSide.keyDowns(for: shortcut) {
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            let recorder = MenuActionRecorder()
            let restore = recorder.swap(into: item)
            NSApp.sendEvent(event)
            restore()
            #expect(recorder.calls == 1, "\(label): \(shortcut.displayText()) \(event.modifierFlags.rawValue)")
            #expect(!terminal.view.performKeyEquivalent(with: event), "\(label): \(shortcut.displayText())")
        }
    }
}
