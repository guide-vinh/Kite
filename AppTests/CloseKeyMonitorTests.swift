import AppKit
@testable import Kite
import Testing

/// ⌘W on the focused tab (FIXBASICS3, `CloseKeyMonitor`): the key match in both presets, and the monitor passes on
/// every key it does not close a tab with (another key, no project window in front, a route to the window), so the
/// menu's Close keeps working. The route itself is `CloseCommandRouterTests`.
@MainActor
struct CloseKeyMonitorTests {
    @Test(arguments: [KeymapPreset.kiteClassic, .jetBrains])
    func commandWIsTheCloseTabKeyInBothPresets(preset: KeymapPreset) throws {
        let shortcut = try #require(ShortcutRegistry.keymap(for: preset).shortcut(for: .closeTerminalTab))
        #expect(CloseKeyMonitor.matches(shortcut, characters: "w", flags: [.command]))
        #expect(CloseKeyMonitor.matches(shortcut, characters: "W", flags: [.command, .capsLock]))
        #expect(!CloseKeyMonitor.matches(shortcut, characters: "w", flags: [.shift, .command]))
        #expect(!CloseKeyMonitor.matches(shortcut, characters: "w", flags: [.option, .command]))
        #expect(!CloseKeyMonitor.matches(shortcut, characters: "w", flags: []))
        #expect(!CloseKeyMonitor.matches(shortcut, characters: "q", flags: [.command]))
    }

    @Test func theMonitorPassesOnEveryKeyThatClosesNoTab() throws {
        let installer = FakeEventMonitorInstaller()
        var asked = 0
        let target: CloseTarget? = nil
        let monitor = CloseKeyMonitor(installer: installer, keymap: { Self.classic }) {
            asked += 1
            return target // No project window in front (Welcome, Settings, a sheet).
        }
        monitor.install()
        monitor.install()
        #expect(installer.installCount == 1)
        #expect(installer.mask == .keyDown)
        let handler = try #require(installer.handler)
        let commandW = try Self.keyDown(characters: "w", modifiers: [.command])
        #expect(handler(commandW) === commandW)
        let commandQ = try Self.keyDown(characters: "q", modifiers: [.command])
        #expect(handler(commandQ) === commandQ)
        #expect(asked == 1, "only the Close Tab key asks for the window in front")
        monitor.remove()
        #expect(!monitor.isInstalled)
    }

    /// No terminal and no editor tab: the route is the window (or nothing), which the monitor leaves to the menu.
    @Test func aWindowRouteIsLeftToTheMenu() {
        let installer = FakeEventMonitorInstaller()
        let monitor = CloseKeyMonitor(installer: installer, keymap: { Self.classic }) {
            CloseTarget(terminal: nil, workspace: nil)
        }
        #expect(!CloseTarget(terminal: nil, workspace: nil).route.closesTab)
        #expect(!monitor.handle(characters: "w", flags: [.command]))
    }

    private static let classic = ShortcutRegistry.keymap(for: .kiteClassic)

    private static func keyDown(characters: String, modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: 0
        ))
    }
}
