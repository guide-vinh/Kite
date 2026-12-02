@testable import CoreKit
import Testing

/// `TerminalForegroundActivity.agent`, the rule the pills and Shift-Return (CODEXNL) share: the path flags or the
/// CLI's command as a process name (any case), Claude Code first.
struct TerminalForegroundActivityAgentTests {
    @Test func idleAndOtherProgramsHaveNoAgent() {
        #expect(TerminalForegroundActivity.idle.agent == nil)
        #expect(TerminalForegroundActivity.running(processNames: ["vim"]).agent == nil)
        #expect(TerminalForegroundActivity.running(processNames: []).agent == nil)
    }

    @Test func pathFlagsName() {
        #expect(TerminalForegroundActivity.running(processNames: ["node"], includesClaude: true).agent == .claude)
        #expect(TerminalForegroundActivity.running(processNames: ["node"], includesCodex: true).agent == .codex)
    }

    @Test func processNamesCountIgnoringCase() {
        #expect(TerminalForegroundActivity.running(processNames: ["Claude"]).agent == .claude)
        #expect(TerminalForegroundActivity.running(processNames: ["CODEX"]).agent == .codex)
        #expect(TerminalForegroundActivity.running(processNames: ["codex-helper"]).agent == nil)
    }

    @Test func claudeWinsWhenBothRun() {
        #expect(TerminalForegroundActivity.running(processNames: ["codex", "claude"]).agent == .claude)
        let flags = TerminalForegroundActivity.running(processNames: [], includesClaude: true, includesCodex: true)
        #expect(flags.agent == .claude)
    }
}
