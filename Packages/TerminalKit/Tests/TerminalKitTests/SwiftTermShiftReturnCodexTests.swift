import AppKit
import Carbon.HIToolbox
import CoreKit
@testable import TerminalKit
import Testing

/// CODEXNL (ADE roadmap G8) on the SwiftTerm view, through the real key path with every byte recorded: Shift-Return
/// with the setting on sends ⌃J while Codex has the foreground, ESC CR for Claude Code and a plain shell (today's
/// bytes), and SwiftTerm's plain CR with the setting off whoever runs. Return stays CR.
@MainActor
struct SwiftTermShiftReturnCodexTests {
    private static let controlJ: [UInt8] = [0x0A]
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let returnKey = UInt16(kVK_Return)

    private func harness(agent: AgentToolKind?, setting: Bool) throws -> TerminalInputHarness {
        let harness = try TerminalInputHarness(mode: .legacy)
        harness.session.terminalView.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: setting) }
        harness.session.terminalView.foregroundAgent = { agent }
        return harness
    }

    private func shiftReturnBytes(agent: AgentToolKind?, setting: Bool) throws -> [UInt8] {
        let harness = try harness(agent: agent, setting: setting)
        try harness.keyDown("\r", keyCode: Self.returnKey, modifiers: .shift)
        return harness.bytes
    }

    @Test func codexGetsControlJ() throws {
        #expect(try shiftReturnBytes(agent: .codex, setting: true) == Self.controlJ)
    }

    @Test func claudeCodeAndThePlainShellKeepEscapeReturn() throws {
        #expect(try shiftReturnBytes(agent: .claude, setting: true) == Self.escapeReturn)
        #expect(try shiftReturnBytes(agent: nil, setting: true) == Self.escapeReturn)
    }

    @Test(arguments: [AgentToolKind.codex, .claude, nil])
    func settingOffSendsAPlainReturn(agent: AgentToolKind?) throws {
        #expect(try shiftReturnBytes(agent: agent, setting: false) == Self.carriageReturn)
    }

    @Test func returnStaysCarriageReturnUnderCodex() throws {
        let harness = try harness(agent: .codex, setting: true)
        try harness.keyDown("\r", keyCode: Self.returnKey)
        #expect(harness.bytes == Self.carriageReturn)
    }
}
