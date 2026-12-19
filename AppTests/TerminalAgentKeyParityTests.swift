import AppKit
@testable import Kite
import SwiftUI
@testable import TerminalKit
import Testing

/// Step 50 A7 (FR-TERM-34): the keys Claude Code and Codex read reach the program from the real terminal
/// view, with the bytes the program receives pinned. Each key is a real key-down built from the keyboard
/// layout (`RealKeyEvent`; ⌥ keys with the left Option key, Option as Meta at its default, left), offered first to the
/// window's views as a key equivalent (none may take it) and then delivered by the window to its first responder, the
/// terminal view, as AppKit does. Four places: the view alone in a window, with its find bar open but the terminal
/// focused, and as the real project window's terminal tab, shown and maximized; the bytes are the same in all
/// four.
///
/// Measured (x1a2): the same bytes for every key and place (`expected`); report 50-peer-x1a2.
@MainActor
@Suite(.serialized)
struct TerminalAgentKeyParityTests {
    enum Place: CaseIterable, CustomStringConvertible {
        case window, findBarOpen, tab, maximized

        var description: String {
            switch self {
            case .window: "window"
            case .findBarOpen: "find bar open"
            case .tab: "project window tab"
            case .maximized: "maximized"
            }
        }
    }

    private static let escape: UInt8 = 0x1B
    private static let delete: UInt8 = 0x7F
    private static let wordLeft = UInt8(ascii: "b")
    private static let wordRight = UInt8(ascii: "f")

    /// The keys in the order they are pressed; Esc last, as it may close the find bar.
    nonisolated static let keys: [(name: String, shortcut: Shortcut)] = [
        ("⌃C", Shortcut(key: "c", modifiers: [.control])),
        ("⌃V", Shortcut(key: "v", modifiers: [.control])),
        ("⌃_", Shortcut(key: "-", modifiers: [.control, .shift])),
        ("⌃G", Shortcut(key: "g", modifiers: [.control])),
        ("⌃O", Shortcut(key: "o", modifiers: [.control])),
        ("⌃R", Shortcut(key: "r", modifiers: [.control])),
        ("⌃T", Shortcut(key: "t", modifiers: [.control])),
        ("⌃J", Shortcut(key: "j", modifiers: [.control])),
        ("⌥↩", Shortcut(key: KeyEquivalent.return.character, modifiers: [.option])),
        ("⌥←", Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.option])),
        ("⌥→", Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [.option])),
        ("⌥⌫", Shortcut(key: KeyEquivalent.delete.character, modifiers: [.option])),
        ("⇧Tab", Shortcut(key: KeyEquivalent.tab.character, modifiers: [.shift])),
        ("Esc", Shortcut(key: KeyEquivalent.escape.character, modifiers: [])),
    ]

    /// The bytes the terminal sends (measured, x1a2). ⌥← / ⌥→ are `ESC b` / `ESC f`, as Terminal.app sends them
    /// (FR-TERM-34a, FIXBASICS 2026-12-09); x1a2 measured the xterm form `CSI 1;3D` / `CSI 1;3C`, which zsh printed
    /// as ";3D" (BASICS2 bug 4). Readline, zsh, vim and Claude Code's input read `ESC b` / `ESC f` as word left /
    /// right.
    private static let shared: [String: [UInt8]] = [
        "⌃C": [0x03], "⌃V": [0x16], "⌃_": [0x1F], "⌃G": [0x07], "⌃O": [0x0F], "⌃R": [0x12], "⌃T": [0x14],
        "⌃J": [0x0A], "⌥↩": [escape, 0x0D], "⌥⌫": [escape, delete], "⇧Tab": Array("\u{1B}[Z".utf8),
        "Esc": [escape], "⌥←": [escape, wordLeft], "⌥→": [escape, wordRight],
    ]

    /// The expected table.
    static func expected() -> [String: [UInt8]] {
        shared
    }

    @Test(arguments: Place.allCases)
    func agentKeysReachTheProgram(place: Place) async throws {
        let terminal = try AgentKeyTerminal()
        let host = try await AgentKeyHost.make(terminal, place: place)
        let expected = Self.expected()
        for (name, shortcut) in Self.keys {
            let event = try Self.keyDown(for: shortcut, in: host.window)
            let before = terminal.sentBytes.count
            #expect(host.window.firstResponder === terminal.view, "\(place) \(name): focus")
            let taken = host.window.performKeyEquivalent(with: event)
            #expect(!taken, "\(place) \(name): a view took it as a key equivalent")
            if !taken {
                host.window.sendEvent(event)
            }
            let sent = Array(terminal.sentBytes[before...])
            #expect(sent == expected[name], "\(place) \(name): \(Self.hex(sent))")
        }
        await host.close()
    }

    /// The real key-down of `shortcut` (characters, key code and flags from the keyboard layout, `RealKeyEvent`; with
    /// Option, the left Option key's), rebuilt with `NSEvent.keyEvent` for `window`. x1a2, measured: in the test host
    /// the text input context turns no in-process `NSEvent(cgEvent:)` into a command (`insertTab:`, `insertBacktab:`,
    /// `cancelOperation:`), so Tab, ⇧Tab and Esc sent nothing; the same values rebuilt
    /// send 09, `CSI Z` and ESC, as a typed key does in the app. Typed text was already known to need this (step 10).
    static func keyDown(for shortcut: Shortcut, in window: NSWindow) throws -> NSEvent {
        let real = try RealKeyEvent.keyDown(for: shortcut)
        let event = shortcut.modifiers.contains(.option) ? try OptionSide.left.applied(to: real) : real
        return try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: event.modifierFlags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: event.characters ?? "", charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "",
            isARepeat: false, keyCode: event.keyCode
        ))
    }

    static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
