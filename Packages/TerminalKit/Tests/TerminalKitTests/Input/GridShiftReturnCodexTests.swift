import AppKit
import Carbon.HIToolbox
import CoreKit
@testable import TerminalKit
import Testing

/// CODEXNL (ADE roadmap G8) on the own terminal, through the real key path: Shift-Return with the setting on sends ⌃J
/// while Codex has the foreground (the byte measured to make a new line in Codex 0.160.0), ESC CR for Claude Code and
/// a plain shell (today's bytes), and a plain CR with the setting off whoever runs. Return stays CR.
@MainActor
struct GridShiftReturnCodexTests {
    private static let controlJ: [UInt8] = [0x0A]
    private static let escapeReturn: [UInt8] = [0x1B, 0x0D]
    private static let carriageReturn: [UInt8] = [0x0D]
    private static let returnKey = UInt16(kVK_Return)

    private func shiftReturnBytes(agent: AgentToolKind?, setting: Bool) throws -> [UInt8] {
        let harness = try GridInputHarness.make(.legacy)
        harness.view.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: setting) }
        harness.view.foregroundAgent = { agent }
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
        let harness = try GridInputHarness.make(.legacy)
        harness.view.inputBehavior = { TerminalInputBehavior(shiftReturnSendsNewline: true) }
        harness.view.foregroundAgent = { .codex }
        try harness.keyDown("\r", keyCode: Self.returnKey)
        #expect(harness.bytes == Self.carriageReturn)
    }
}
