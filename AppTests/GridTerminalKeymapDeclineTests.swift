import AppKit
@testable import Kite
import SwiftUI
import TerminalKit
import Testing

/// Kite's own terminal view (`TerminalGridView`, made by the app's engine switch, `HostedEngineTerminal`) declines
/// every key of BOTH keymap presets, so each reaches the main menu, and writes no bytes for them, but for ⌘⌫ in
/// `keyDown` (FR-TERM-34a). The list is derived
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

    /// The bytes FR-TERM-34a sends for `shortcut`: ⌃A, ⌃E and ⌃U for ⌘←, ⌘→ and ⌘⌫ (in every keyboard mode and
    /// Option as Meta setting); nothing for any other key.
    private static func lineEditingBytes(_ shortcut: Shortcut) -> [UInt8] {
        guard shortcut.modifiers == [.command] else { return [] }
        return switch shortcut.key {
        case KeyEquivalent.leftArrow.character: [0x01]
        case KeyEquivalent.rightArrow.character: [0x05]
        case KeyEquivalent.delete.character: [0x15]
        default: []
        }
    }

    @Test(arguments: HostedEngineTerminal.KeyboardMode.allCases, KiteOptionAsMeta.allCases)
    func gridViewDeclinesEveryPresetKeyAndSendsNothing(
        mode: HostedEngineTerminal.KeyboardMode, optionAsMeta: KiteOptionAsMeta
    ) throws {
        let terminal = try HostedEngineTerminal(optionAsMeta: optionAsMeta, mode: mode)
        defer { terminal.window.close() }
        #expect(terminal.window.firstResponder === terminal.view)
        var expected: [UInt8] = []
        for shortcut in Self.shortcuts {
            let label = shortcut.displayText(locale: Self.english)
            for event in try OptionSide.keyDowns(for: shortcut) {
                #expect(!terminal.view.performKeyEquivalent(with: event), "\(label)")
                #expect(terminal.window.contentView?.performKeyEquivalent(with: event) == false, "\(label)")
                // A ⌘ key never reaches the program when AppKit hands it to `keyDown` (no menu item took it), except
                // the Mac's line-editing keys ⌘← ⌘→ ⌘⌫, which send exactly their bytes (FR-TERM-34a: ⌘⌫ is Move to
                // Trash, disabled while the terminal has focus, so it deletes to the line start as in Terminal.app).
                // Keys without ⌘ (⌥F12, ⌃`, ⌃⇧=, ⌥⇧↑) are terminal keys when no menu item takes them: AppKit offers
                // them to the main menu first, so only the declining half applies to them.
                if shortcut.modifiers.contains(.command) {
                    let before = terminal.sentBytes.count
                    terminal.view.keyDown(with: event)
                    let sent = Array(terminal.sentBytes[before...])
                    #expect(sent == Self.lineEditingBytes(shortcut), "\(mode) \(optionAsMeta) \(label): \(sent)")
                    expected += Self.lineEditingBytes(shortcut)
                }
            }
        }
        #expect(terminal.sentBytes == expected, "\(mode) \(optionAsMeta): \(terminal.sentBytes)")
        // A string-built event: a layout-converted `CGEvent` without a Unicode string is swallowed by the input
        // context in-process (TerminalKit `GridInputHarness`, "harness limit"), which a real keyboard never does.
        let letter = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: terminal.window.windowNumber, context: nil, characters: "a", charactersIgnoringModifiers: "a",
            isARepeat: false, keyCode: 0
        ))
        let beforeLetter = terminal.sentBytes.count
        terminal.view.keyDown(with: letter)
        #expect(Array(terminal.sentBytes[beforeLetter...]) == Array("a".utf8), "the recorder is live: a letter is sent")
    }
}
