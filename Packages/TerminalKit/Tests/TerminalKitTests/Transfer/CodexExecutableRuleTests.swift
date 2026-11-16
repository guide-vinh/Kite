import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// The Codex CLI by its resolved executable path (A8): a path component named `codex`, ignoring case; and which
/// foreground activity counts as an AI agent for ⌘V of an image.
struct CodexExecutableRuleTests {
    @Test(arguments: [
        // npm: the launcher runs the native binary from the package's vendor folder.
        ("/u/.nvm/versions/node/v22.1.0/lib/node_modules/@openai/codex/vendor/aarch64-apple-darwin/codex/codex", true),
        ("/opt/homebrew/lib/node_modules/@openai/codex/vendor/x86_64-apple-darwin/codex/codex", true),
        // Homebrew formula and cask (the cask's binary keeps its target triple in its file name).
        ("/opt/homebrew/Cellar/codex/0.46.0/bin/codex", true),
        ("/opt/homebrew/Caskroom/codex/0.46.0/codex-aarch64-apple-darwin", true),
        // Short name (no readable path).
        ("codex", true),
        ("Codex", true),
        // The launcher itself is node; a component that merely contains "codex" is not one.
        ("/usr/local/bin/node", false),
        ("/x/codexer/bin/tool", false),
        ("/x/my-codex/bin/tool", false),
        ("", false),
    ])
    func isCodex(path: String, expected: Bool) {
        #expect(CodexExecutableRule.isCodex(executablePath: path) == expected, "\(path)")
    }

    @Test func onlyClaudeOrCodexInTheForegroundIsAnAgent() {
        #expect(!TerminalForegroundActivity.idle.runsAIAgent)
        #expect(!TerminalForegroundActivity.running(processNames: ["vim"]).runsAIAgent)
        #expect(TerminalForegroundActivity.running(processNames: ["2.1.3"], includesClaude: true).runsAIAgent)
        #expect(TerminalForegroundActivity.running(processNames: ["node", "codex"], includesCodex: true).runsAIAgent)
    }

    @Test func missingProcessGroupIsNeitherAgent() {
        let processes = LibprocForegroundProcessInspector.processes(inGroup: pid_t.max)
        #expect(!processes.includesClaude && !processes.includesCodex)
    }
}
