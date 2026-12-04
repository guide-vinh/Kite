import AppKit
@testable import Kite
import SwiftUI
@testable import TerminalKit
import Testing

/// Step 50 x1a2 (FR-TERM-28, FR-TERM-33): Shift-Return through the real project window's terminal tab, on the real
/// view as the app makes it: a real key-down from the keyboard layout, offered as a key equivalent first (no view may
/// take it), then delivered by the window. ESC CR with the switch on, CR with it off.
@MainActor
@Suite(.serialized)
struct TerminalShiftReturnTabTests {
    private static let shiftReturn = Shortcut(key: KeyEquivalent.return.character, modifiers: [.shift])

    private func press(_ terminal: AgentKeyTerminal, in host: AgentKeyHost) throws -> [UInt8] {
        let before = terminal.sentBytes.count
        #expect(host.window.firstResponder === terminal.view, "focus")
        let event = try TerminalAgentKeyParityTests.keyDown(for: Self.shiftReturn, in: host.window)
        let taken = host.window.performKeyEquivalent(with: event)
        #expect(!taken, "a view took Shift-Return as a key equivalent")
        if !taken {
            host.window.sendEvent(event)
        }
        return Array(terminal.sentBytes[before...])
    }

    @Test(arguments: [true, false])
    func shiftReturnThroughTheProjectWindowsTab(setting: Bool) async throws {
        let terminal = try AgentKeyTerminal()
        terminal.store.set(setting, for: AppSettings.terminalShiftReturnSendsNewline)
        let host = try await AgentKeyHost.make(terminal, place: .tab)
        let expected: [UInt8] = setting ? [0x1B, 0x0D] : [0x0D]
        let sent = try press(terminal, in: host)
        #expect(sent == expected, "setting \(setting): \(TerminalAgentKeyParityTests.hex(sent))")
        await host.close()
    }
}
