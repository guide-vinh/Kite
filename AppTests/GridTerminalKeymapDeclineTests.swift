import AppKit
@testable import Kite
import TerminalKit
import Testing

/// Kite's own terminal view (`TerminalGridView`, made by the app's engine switch, `HostedEngineTerminal`) declines
/// every key of BOTH keymap presets, so each reaches the main menu, and writes no bytes for them. The list is derived
/// from the presets' `Keymap.bindings` (every action, every context) plus the reserved system keys (⌘, ⌘Q ⌘C ...), so a
/// new binding is covered without editing this test. It lives in the App tests because TerminalKit cannot see App's
/// keymap (a Kit → App dependency is not allowed); TerminalKit keeps its own fixed-list ports (`GridMenuKeyEquivalent`
/// and friends). Each key is a real layout event (`RealKeyEvent`); a key with Option is sent once per Option side.
/// Run for both keyboard modes and every Option-as-Meta setting.
@MainActor
struct GridTerminalKeymapDeclineTests {
    /// Every distinct key of both presets and the reserved system keys.
    private static var shortcuts: [Shortcut] {
        let bound = KeymapPreset.allCases.flatMap { ShortcutRegistry.keymap(for: $0).bindings.map(\.shortcut) }
        return Array(Set(bound).union(ShortcutRegistry.reservedSystemShortcuts))
    }

    /// The keys the merge brief (round M3 item 1) and round A1 item 9 name; the derived list must hold each.
    private static let namedKeys: Set<String> = [
        "⇧⌘O", "⇧⌘A", "⌘E", "⌘1", "⌘2", "⌘3", "⌘9", "⌘0", "⌥F12", "⌘L", "⌃⇧=", "⌃⇧-", "⌃⇧0", "⇧⌘P", "⌃backtick", "⌘⌫",
        "⌥⇧↑", "⌥⇧↓", "⌥⌘[", "⌥⌘]", "⌘/", "⌘D", "⌘R", "⌥⌘F",
        "⌥⌘1", "⌥⌘2", "⌥⌘3", "⌥⌘4", "⌥⌘5", "⌥⌘6", "⌥⌘7", "⌥⌘8", "⌥⌘9",
    ]

    private static let english = Locale(identifier: "en")

    @Test func theDerivedListHoldsEveryNamedKey() {
        let derived = Set(Self.shortcuts.map { $0.displayText(locale: Self.english) })
        #expect(Self.namedKeys.subtracting(derived).isEmpty, "missing: \(Self.namedKeys.subtracting(derived))")
    }

    @Test(arguments: HostedEngineTerminal.KeyboardMode.allCases, KiteOptionAsMeta.allCases)
    func gridViewDeclinesEveryPresetKeyAndSendsNothing(
        mode: HostedEngineTerminal.KeyboardMode, optionAsMeta: KiteOptionAsMeta
    ) throws {
        let terminal = try HostedEngineTerminal(engine: .kite, optionAsMeta: optionAsMeta, mode: mode)
        defer { terminal.window.close() }
        #expect(terminal.window.firstResponder === terminal.view)
        for shortcut in Self.shortcuts {
            let label = shortcut.displayText(locale: Self.english)
            for event in try OptionSide.keyDowns(for: shortcut) {
                #expect(!terminal.view.performKeyEquivalent(with: event), "\(label)")
                #expect(terminal.window.contentView?.performKeyEquivalent(with: event) == false, "\(label)")
                // A ⌘ key never reaches the program, even when AppKit hands it to `keyDown` (no menu item took it).
                // Keys without ⌘ (⌥F12, ⌃`, ⌃⇧=, ⌥⇧↑) are terminal keys when no menu item takes them: AppKit offers
                // them to the main menu first, so only the declining half applies to them.
                if shortcut.modifiers.contains(.command) {
                    terminal.view.keyDown(with: event)
                }
            }
        }
        #expect(terminal.sentBytes.isEmpty, "\(mode) \(optionAsMeta): \(terminal.sentBytes)")
        // A string-built event: a layout-converted `CGEvent` without a Unicode string is swallowed by the input
        // context in-process (TerminalKit `GridInputHarness`, "harness limit"), which a real keyboard never does.
        let letter = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: terminal.window.windowNumber, context: nil, characters: "a", charactersIgnoringModifiers: "a",
            isARepeat: false, keyCode: 0
        ))
        terminal.view.keyDown(with: letter)
        #expect(terminal.sentBytes == Array("a".utf8), "the recorder is live: a plain letter reaches the shell")
    }
}
