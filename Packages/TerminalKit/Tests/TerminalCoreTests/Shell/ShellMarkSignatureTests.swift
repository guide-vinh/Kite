@testable import TerminalCore
import Testing

/// Brief 49 fix round 2, N1, on Kite's own screen: with the session's nonce, a row's `C` and `D` come only from OSC 633
/// marks signed with it, and a `D` counts only after its prompt's `C`. Marks printed by a program (a `cat` of a log,
/// a remote shell's VS Code marks) neither finish the running command nor paint a failure mark.
struct ShellMarkSignatureTests {
    private static let nonce = "00112233445566778899aabbccddeeff"

    private static func mark(_ body: String) -> [UInt8] {
        OSCInput.bel(body)
    }

    private static func prompt() -> [UInt8] {
        mark("133;A") + mark("633;A") + FixtureBytes.text("% ")
    }

    private static func signedStart() -> [UInt8] {
        mark("133;C") + mark("633;C;" + nonce)
    }

    private static func signedFinish(_ exit: Int) -> [UInt8] {
        mark("133;D;\(exit)") + mark("633;D;\(exit);" + nonce)
    }

    /// Marks as any program could print them: unsigned, both numbers, and a wrong nonce.
    private static func forged(exit: Int) -> [UInt8] {
        mark("133;C") + mark("633;C") + mark("133;D;\(exit)") + mark("633;D;\(exit)")
            + mark("633;D;\(exit);ffeeddccbbaa99887766554433221100")
    }

    private static func emulator(nonce: String = nonce) -> TerminalEmulator {
        TerminalEmulator(
            columns: 30, rows: 12, scrollbackLineCap: 100,
            maxScrollbackBytes: TerminalLimits.maxScrollbackBytes, maxStyles: TerminalLimits.maxStyles,
            configuration: TerminalEmulatorConfiguration(shellIntegrationNonce: nonce)
        )
    }

    @Test func aForgedFinishWhileACommandRunsDoesNotFinishIt() {
        var emulator = Self.emulator()
        emulator.feed(Self.prompt() + FixtureBytes.text("cat log\r\n") + Self.signedStart())
        emulator.feed(FixtureBytes.text("line one\r\n") + Self.forged(exit: 1) + FixtureBytes.text("line two\r\n"))
        #expect(emulator.screen.shellPromptRecords().first?.commandFinishedLine == nil, "still running")
        emulator.feed(Self.signedFinish(0) + Self.prompt())
        let records = emulator.screen.shellPromptRecords()
        #expect(records.count == 2)
        #expect(records.first?.exitStatus == 0)
        #expect(records.first?.commandFinishedLine == 3, "the shell's own D after the output")
        #expect(TerminalCommandBlocks.failedPrompts(in: records).isEmpty)
    }

    @Test func forgedMarksAtAnIdlePromptPaintNoFailure() {
        var emulator = Self.emulator()
        emulator.feed(Self.prompt() + Self.forged(exit: 2))
        emulator.feed(Self.mark("133;A") + Self.forged(exit: 1) + Self.mark("133;A")) // a whole forged block
        let records = emulator.screen.shellPromptRecords()
        #expect(records.allSatisfy { $0.commandStartLine == nil && $0.exitStatus == nil })
        #expect(TerminalCommandBlocks.failedPrompts(in: records).isEmpty)
    }

    @Test func aSignedFinishBeforeItsStartIsIgnored() {
        var emulator = Self.emulator()
        emulator.feed(Self.prompt() + Self.signedFinish(1))
        #expect(emulator.screen.shellPromptRecords().first?.exitStatus == nil)
        emulator.feed(FixtureBytes.text("false\r\n") + Self.signedStart() + Self.signedFinish(1) + Self.prompt())
        let failed = TerminalCommandBlocks.failedPrompts(in: emulator.screen.shellPromptRecords())
        #expect(failed == [TerminalFailedPrompt(line: 0, exitStatus: 1)])
    }

    /// Without a nonce (no Kite integration) OSC 133 alone marks rows, but a `D` still needs its `C` first.
    @Test func withoutANonceSemanticPromptsMarkRowsAndDNeedsC() {
        var emulator = Self.emulator(nonce: "")
        emulator.feed(Self.mark("133;A") + FixtureBytes.text("% x\r\n") + Self.mark("133;D;1"))
        #expect(emulator.screen.shellPromptRecords().first?.exitStatus == nil)
        emulator.feed(FixtureBytes.text("y\r\n") + Self.mark("133;C") + Self.mark("133;D;1") + Self.mark("133;A"))
        #expect(emulator.screen.shellPromptRecords().first?.exitStatus == 1)
    }
}
