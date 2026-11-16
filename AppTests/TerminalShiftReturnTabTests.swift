import AppKit
@testable import Kite
import SwiftUI
@testable import TerminalKit
import Testing

/// Step 50 x1a2 (FR-TERM-28, FR-TERM-33): Shift-Return through the real project window's terminal tab, on each engine's
/// real view as the app makes it: a real key-down from the keyboard layout, offered as a key equivalent first (no view
/// may take it), then delivered by the window. ESC CR with the switch on, CR with it off. On SwiftTerm the same after a
/// program printed a kitty keyboard push (`CSI > 5 u`, through the pty output path `dataReceived`): Kite keeps the
/// push from SwiftTerm, so its flags stay empty and the bytes do not change.
@MainActor
@Suite(.serialized)
struct TerminalShiftReturnTabTests {
    private static let shiftReturn = Shortcut(key: KeyEquivalent.return.character, modifiers: [.shift])
    private static let kittyPush = "\u{1B}[>5u"

    private func press(_ terminal: AgentKeyTerminal, in host: AgentKeyHost) throws -> [UInt8] {
        let before = terminal.sentBytes.count
        #expect(host.window.firstResponder === terminal.view, "\(terminal.engine): focus")
        let event = try TerminalAgentKeyParityTests.keyDown(for: Self.shiftReturn, in: host.window)
        let taken = host.window.performKeyEquivalent(with: event)
        #expect(!taken, "\(terminal.engine): a view took Shift-Return as a key equivalent")
        if !taken {
            host.window.sendEvent(event)
        }
        return Array(terminal.sentBytes[before...])
    }

    @Test(arguments: TerminalEngineChoice.allCases, [true, false])
    func shiftReturnThroughTheProjectWindowsTab(engine: TerminalEngineChoice, setting: Bool) async throws {
        let terminal = try AgentKeyTerminal(engine: engine)
        terminal.store.set(setting, for: AppSettings.terminalShiftReturnSendsNewline)
        let host = try await AgentKeyHost.make(terminal, place: .tab)
        let expected: [UInt8] = setting ? [0x1B, 0x0D] : [0x0D]
        let sent = try press(terminal, in: host)
        #expect(sent == expected, "\(engine) setting \(setting): \(TerminalAgentKeyParityTests.hex(sent))")
        if engine == .swiftTerm {
            let view = try #require(terminal.view as? KiteTerminalView)
            view.dataReceived(slice: Array(Self.kittyPush.utf8)[...])
            #expect(view.getTerminal().keyboardEnhancementFlags.isEmpty, "the push did not reach SwiftTerm")
            let afterPush = try press(terminal, in: host)
            let hex = TerminalAgentKeyParityTests.hex(afterPush)
            #expect(afterPush == expected, "after a push, setting \(setting): \(hex)")
        }
        await host.close()
    }
}
