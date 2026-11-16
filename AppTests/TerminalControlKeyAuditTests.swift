import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 A7 (FR-TERM-34): no Kite menu key without ⌘ takes a key from a focused terminal. A main-menu key equivalent
/// is offered to the menu before the terminal view's `keyDown`, so a `.global` binding without ⌘ would never reach
/// Claude Code or Codex (JetBrains ⌃⇧- is ⌃_, Claude Code's undo). In both presets every such binding is on the
/// allowlist below, and the former offenders are `.globalExceptTerminal`: with a terminal focused their menu items
/// have no key (`Keymap.menuShortcut(for:terminalFocused:)`), elsewhere they keep it.
struct TerminalControlKeyAuditTests {
    /// The keys without ⌘ that may act while a terminal has focus: ⌃Tab / ⌃⇧Tab (the editor's own tab keys, never a
    /// menu key), ⌃` (Kite classic Terminal tool window) and ⌃⇧` (Branches…), and ⌥F12, JetBrains' Terminal tool
    /// window (the same action as ⌃`: it hides the terminal from the terminal, as in IntelliJ).
    static let allowlist: Set<Shortcut> = [
        Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control]),
        Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control, .shift]),
        Shortcut(key: "`", modifiers: [.control]),
        Shortcut(key: "`", modifiers: [.control, .shift]),
        Shortcut(key: ShortcutRegistry.functionKey12, modifiers: [.option]),
    ]

    /// The bindings of step 50's audit that moved out of `.global`.
    static let formerOffenders: [ShortcutAction] = [
        .codeFontBigger, .codeFontSmaller, .codeFontActualSize, .selectNextOccurrence, .moveLineUp, .moveLineDown,
    ]

    /// The keys Claude Code and Codex read (`TerminalAgentKeyParityTests`).
    static var agentKeys: [Shortcut] {
        TerminalAgentKeyParityTests.keys.map(\.shortcut)
    }

    @Test(arguments: KeymapPreset.allCases)
    func everyGlobalKeyWithoutCommandIsAllowed(preset: KeymapPreset) {
        let offenders = ShortcutRegistry.keymap(for: preset).bindings.filter {
            $0.context == .global && !$0.shortcut.modifiers.contains(.command) && !Self.allowlist.contains($0.shortcut)
        }
        #expect(offenders.isEmpty, "\(preset): \(offenders.map { "\($0.action) \($0.shortcut.displayText())" })")
    }

    /// Supervisor decision (x1a2): ⌥F12 stays on the allowlist only because it is a registry binding that Settings →
    /// Keymap lists. It is JetBrains' Terminal tool window key (`.global`), the Keymap row shows "⌥F12", and every
    /// allowlisted key bound in a preset is listed in that preset's Keymap the same way.
    @MainActor
    @Test func optionF12IsARegistryKeyShownInTheKeymap() throws {
        let optionF12 = Shortcut(key: ShortcutRegistry.functionKey12, modifiers: [.option])
        let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
        #expect(jetBrains.shortcut(for: .showTerminalToolWindow) == optionF12)
        #expect(ShortcutRegistry.context(of: .showTerminalToolWindow) == .global)
        let english = Locale(identifier: "en")
        let row = try #require(KeymapTable.rows(for: jetBrains, bundle: .main, locale: english).first {
            $0.kind == .action(.showTerminalToolWindow)
        })
        #expect(!row.isUnbound)
        #expect(row.shortcutText == "⌥F12")
        for preset in KeymapPreset.allCases {
            let keymap = ShortcutRegistry.keymap(for: preset)
            let rows = KeymapTable.rows(for: keymap, bundle: .main, locale: english)
            for binding in keymap.bindings where Self.allowlist.contains(binding.shortcut) {
                let text = binding.shortcut.displayText(bundle: .main, locale: english)
                #expect(
                    rows.contains { $0.kind == .action(binding.action) && $0.shortcutText == text },
                    "\(preset) \(binding.action) \(text)"
                )
            }
        }
    }

    /// The offenders the audit found: JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0 (View > Bigger / Smaller / Actual Size), ⌃G (Select
    /// Next Occurrence), ⌥⇧↑ / ⌥⇧↓ (Move Line Up / Down). Each is `.globalExceptTerminal` and still bound, so it still
    /// shows in Settings → Keymap and passes the conflict tests (`KeymapConflictTests`).
    @Test(arguments: KeymapPreset.allCases)
    func formerOffendersAreOffWhileATerminalHasFocus(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for action in Self.formerOffenders {
            #expect(ShortcutRegistry.context(of: action) == .globalExceptTerminal, "\(action)")
            let shortcut = keymap.shortcut(for: action)
            #expect(keymap.menuShortcut(for: action, terminalFocused: false) == shortcut, "\(preset) \(action)")
            let keepsKey = shortcut?.modifiers.contains(.command) == true
            let focused = keymap.menuShortcut(for: action, terminalFocused: true)
            #expect(focused == (keepsKey ? shortcut : nil), "\(preset) \(action)")
        }
        #expect(keymap.conflicts().isEmpty, "\(preset): \(keymap.conflicts())")
    }

    /// JetBrains' own offenders by key: with a terminal focused none of them is a menu key any more.
    @Test func jetBrainsControlShiftKeysGoToTheTerminal() {
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let keys = ["=", "-", "0"].map { Shortcut(key: Character($0), modifiers: [.control, .shift]) }
            + [Shortcut(key: "g", modifiers: [.control])]
        for key in keys {
            let bound = keymap.bindings.filter { $0.shortcut == key }
            #expect(bound.count == 1, "\(key.displayText()) is still bound once")
            for binding in bound {
                #expect(keymap.menuShortcut(for: binding.action, terminalFocused: true) == nil, "\(key.displayText())")
            }
        }
    }

    /// No agent key is a menu key that acts while a terminal has focus, in either preset: each binding of it is
    /// focus-local (editor, tree, Changes, diff) or `.globalExceptTerminal` without ⌘.
    @Test(arguments: KeymapPreset.allCases)
    func noAgentKeyActsWithTheTerminalFocused(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for key in Self.agentKeys {
            for binding in keymap.bindings where binding.shortcut == key {
                let keepsKey = keymap.menuShortcut(for: binding.action, terminalFocused: true) != nil
                let acts = [.global, .terminal].contains(binding.context)
                    || (binding.context == .globalExceptTerminal && keepsKey)
                #expect(!acts, "\(preset) \(key.displayText()): \(binding.action) \(binding.context)")
            }
        }
    }

    /// A menu key that the focused terminal does not take as a key equivalent reaches nothing in the menu once it has
    /// no key there: the real ⌃⇧- key-down matches an AppKit item that has the key, and no longer one whose key was
    /// taken off, as `ViewCommands` does with the terminal focused.
    @MainActor
    @Test func aWithdrawnKeyNoLongerMatchesTheMenuItem() throws {
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let smaller = try #require(keymap.shortcut(for: .codeFontSmaller))
        let event = try RealKeyEvent.keyDown(for: smaller)
        for terminalFocused in [false, true] {
            let menu = NSMenu()
            let recorder = MenuActionRecorder()
            let key = keymap.menuShortcut(for: .codeFontSmaller, terminalFocused: terminalFocused)
            let item = NSMenuItem(
                title: "Smaller", action: #selector(MenuActionRecorder.record(_:)),
                keyEquivalent: key?.menuKeyEquivalent ?? ""
            )
            item.keyEquivalentModifierMask = key?.modifierFlags ?? []
            item.target = recorder
            menu.addItem(item)
            #expect(menu.performKeyEquivalent(with: event) == !terminalFocused, "terminal focused: \(terminalFocused)")
            #expect(recorder.calls == (terminalFocused ? 0 : 1))
        }
    }
}
