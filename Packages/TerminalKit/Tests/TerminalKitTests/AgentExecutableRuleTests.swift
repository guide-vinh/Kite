import CoreKit
import Darwin
@testable import TerminalKit
import Testing

/// The one agent rule (step 50 A2; the Claude cases of round 3 and the Codex cases of A8): a path component named
/// `claude` or `codex`, ignoring case; and which foreground activity counts as an AI agent.
struct AgentExecutableRuleTests {
    @Test(arguments: [
        // Homebrew cask style: the file name is `claude`.
        ("/opt/x/claude-code/1.0/claude", true),
        // Native installer: `~/.local/bin/claude` resolves to a versioned file under a `claude` folder.
        ("/u/.local/share/claude/versions/2.1.3", true),
        ("/u/.local/share/Claude/versions/2.1.3", true),
        // Short name (no readable path).
        ("claude", true),
        ("CLAUDE", true),
        // npm runs as node; arguments are not read.
        ("/usr/bin/node", false),
        // A component that merely starts with "claude" is not one.
        ("/x/claudette/bin/tool", false),
        ("/x/claude-code/bin/node", false),
        // The Claude desktop app matches through its file name `Claude` (the file-name rule), not `Claude.app`.
        ("/Applications/Claude.app/Contents/MacOS/Claude", true),
        ("/Applications/Claude.app/Contents/MacOS/helper", false),
        ("", false),
    ])
    func isClaude(path: String, expected: Bool) {
        #expect(AgentExecutableRule.isAgent(.claude, executablePath: path) == expected, "\(path)")
        #expect(!AgentExecutableRule.isAgent(.codex, executablePath: path), "\(path) is not Codex")
    }

    @Test(arguments: [
        // npm: the launcher runs the native binary from the package's vendor folder.
        ("/u/.nvm/versions/node/v22.1.0/lib/node_modules/@openai/codex/vendor/aarch64-apple-darwin/codex/codex", true),
        ("/opt/homebrew/lib/node_modules/@openai/codex/vendor/x86_64-apple-darwin/codex/codex", true),
        ("/u/.volta/tools/image/packages/@openai/codex/lib/node_modules/@openai/codex/vendor/x/codex/codex", true),
        // Homebrew formula and cask (the cask's binary keeps its target triple in its file name).
        ("/opt/homebrew/Cellar/codex/0.46.0/bin/codex", true),
        ("/usr/local/Cellar/codex/0.46.0/bin/codex", true),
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
        #expect(AgentExecutableRule.isAgent(.codex, executablePath: path) == expected, "\(path)")
        #expect(!AgentExecutableRule.isAgent(.claude, executablePath: path), "\(path) is not Claude")
    }

    @Test func aPathWithBothComponentsNamesBoth() {
        #expect(AgentExecutableRule.agents(executablePath: "/x/claude/tools/codex") == [.claude, .codex])
        #expect(AgentExecutableRule.agents(executablePath: "/usr/bin/vim").isEmpty)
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
