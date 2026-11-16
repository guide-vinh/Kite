import CoreKit

/// What a project's terminals run, for its rail tile: any foreground job other than the idle shell, and whether one of
/// them is Claude Code.
///
/// Claude is detected when a foreground process's executable name is `claude` (ignoring case), or when TerminalKit
/// flags the activity (`includesClaude`: a component of the resolved executable path, `proc_pidpath`, is `claude`).
/// Detected: the Homebrew cask (`…/Caskroom/claude-code/<version>/claude`) and the native installer (its
/// `~/.local/bin/claude` link resolves to `~/.local/share/claude/versions/<version>`). Not detected: an npm install (it
/// runs as `node …/claude-code/cli.js`; Kite does not read process arguments); it shows only as "terminal running".
struct ProjectTerminalStatus: Sendable, Equatable {
    /// The executable name of the Claude Code CLI.
    static let claudeProcessName = "claude"

    let isTerminalRunning: Bool
    let claude: ProjectClaudeActivity

    static let idle = ProjectTerminalStatus(isTerminalRunning: false, claude: .none)

    init(isTerminalRunning: Bool, claude: ProjectClaudeActivity) {
        self.isTerminalRunning = isTerminalRunning
        self.claude = claude
    }

    /// The status of a project whose terminal sessions report `activities` (one per running session).
    init(activities: [TerminalForegroundActivity]) {
        var running = false
        var isClaude = false
        for activity in activities {
            if case let .running(processNames, includesClaude, _) = activity {
                running = true
                isClaude = isClaude || includesClaude || processNames.contains(where: Self.isClaudeName)
            }
        }
        isTerminalRunning = running
        claude = isClaude ? .running : .none
    }

    /// Whether `name` is the CLI's executable name, ignoring case.
    private static func isClaudeName(_ name: String) -> Bool {
        name.caseInsensitiveCompare(claudeProcessName) == .orderedSame
    }
}
