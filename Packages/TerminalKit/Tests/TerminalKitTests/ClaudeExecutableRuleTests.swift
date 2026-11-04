@testable import TerminalKit
import Testing

/// The Claude Code CLI by its resolved executable path: a path component named `claude`, ignoring case.
struct ClaudeExecutableRuleTests {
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
        #expect(ClaudeExecutableRule.isClaude(executablePath: path) == expected, "\(path)")
    }
}
