import Foundation

/// Which AI agent CLI a process is, from its resolved executable path (`proc_pidpath`; step 50 A2 generalises the
/// Claude rule of round 3 and the Codex rule of A8 into this one rule).
///
/// Rule: some path component equals the agent's component, ignoring case.
/// - `claude`: an executable whose file name is `claude` (the Homebrew cask's
///   `…/Caskroom/claude-code/<version>/claude`), or the native installer, whose `~/.local/bin/claude` link resolves
///   to `~/.local/share/claude/versions/<version>`.
///   The Claude desktop app (`/Applications/Claude.app/Contents/MacOS/Claude`) matches through its file name `Claude`;
///   `Claude.app` itself is not a `claude` component. It is a foreground job only when started from the shell.
/// - `codex`: the npm package, whose launcher (`node …/bin/codex.js`) runs the native binary
///   `…/node_modules/@openai/codex/vendor/<target triple>/codex/codex` in the same process group; Homebrew's formula
///   (`…/Cellar/codex/<version>/bin/codex`) and cask (`…/Caskroom/codex/<version>/…`, whatever the binary's own name).
///
/// Not covered: an npm install of Claude Code runs as `node …/claude-code/cli.js`; telling it apart needs the process
/// arguments (`sysctl(KERN_PROCARGS2)`), which Kite does not read. Only the path is read, never the arguments; the path
/// is never logged.
enum AgentExecutableRule {
    /// An agent the rule knows, with the path component (and executable name) that names it.
    enum Agent: String, CaseIterable, Sendable {
        case claude
        case codex

        /// The path component (and executable name) of the agent's CLI.
        var component: String {
            rawValue
        }
    }

    private static let separator: Character = "/"

    /// The agents `path` (a resolved executable path, or a bare executable name) names; empty for any other program.
    static func agents(executablePath path: String) -> Set<Agent> {
        var found: Set<Agent> = []
        for part in path.split(separator: separator) {
            for agent in Agent.allCases where part.caseInsensitiveCompare(agent.component) == .orderedSame {
                found.insert(agent)
            }
        }
        return found
    }

    /// Whether `path` names `agent`'s CLI.
    static func isAgent(_ agent: Agent, executablePath path: String) -> Bool {
        agents(executablePath: path).contains(agent)
    }
}
