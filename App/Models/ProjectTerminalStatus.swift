import CoreKit

/// What a project's terminals run, for its rail tile: any foreground job other than the idle shell, and whether one of
/// them is an AI agent (Claude Code or Codex, step 50 A2).
///
/// An agent is detected when a foreground process's executable name is `claude` or `codex` (ignoring case), or when
/// TerminalKit flags the activity (`includesClaude` / `includesCodex`: a component of the resolved executable path,
/// `proc_pidpath`, is `claude` / `codex`, `AgentExecutableRule`). Detected: Claude's Homebrew cask
/// (`…/Caskroom/claude-code/<version>/claude`) and native installer (its `~/.local/bin/claude` link resolves to
/// `~/.local/share/claude/versions/<version>`); Codex from npm (`…/@openai/codex/vendor/<triple>/codex/codex`) and
/// Homebrew. Not detected: an npm install of Claude Code (it runs as `node …/claude-code/cli.js`; Kite does not read
/// process arguments); it shows only as "terminal running".
struct ProjectTerminalStatus: Sendable, Equatable {
    /// The executable name of the Claude Code CLI.
    static let claudeProcessName = TerminalAgentKind.claude.processName

    let isTerminalRunning: Bool
    /// `.running` while any agent runs (the rail's sparkle badge).
    let claude: ProjectClaudeActivity
    /// Which agent runs (Claude first when both do); `nil` when none.
    let agent: TerminalAgentKind?

    static let idle = ProjectTerminalStatus(isTerminalRunning: false, claude: .none)

    /// - Parameter agent: which agent runs; by default Claude while `claude` is `.running`.
    init(isTerminalRunning: Bool, claude: ProjectClaudeActivity, agent: TerminalAgentKind? = nil) {
        self.isTerminalRunning = isTerminalRunning
        self.claude = claude
        self.agent = claude == .running ? agent ?? .claude : nil
    }

    /// The status of a project whose terminal sessions report `activities` (one per running session).
    init(activities: [TerminalForegroundActivity]) {
        var running = false
        var found: [TerminalAgentKind] = []
        for activity in activities {
            if case let .running(processNames, includesClaude, includesCodex) = activity {
                running = true
                let agent = TerminalAgentKind.detect(
                    processNames: processNames, includesClaude: includesClaude, includesCodex: includesCodex
                )
                found += agent.map { [$0] } ?? []
            }
        }
        isTerminalRunning = running
        agent = found.contains(.claude) ? .claude : found.first
        claude = agent == nil ? .none : .running
    }
}
