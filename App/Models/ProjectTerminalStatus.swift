import CoreKit

/// What a project's terminals run, for its rail tile: any foreground job other than the idle shell, and whether one of
/// them is Claude Code.
///
/// Claude is detected by the foreground process's executable name (`proc_pidpath`'s last component) being `claude`,
/// ignoring case. `proc_pidpath` returns the resolved executable path, so only an executable whose file name is itself
/// `claude` is detected, e.g. the Homebrew cask (`…/Caskroom/claude-code/<version>/claude`). Not detected: the native
/// installer (its `~/.local/bin/claude` symlink resolves to a file named after its version) and an npm install (it
/// runs as `node`); both show only as "terminal running".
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
        var names: [String] = []
        var running = false
        for activity in activities {
            if case let .running(processNames) = activity {
                running = true
                names += processNames
            }
        }
        isTerminalRunning = running
        let isClaude = names.contains { $0.caseInsensitiveCompare(Self.claudeProcessName) == .orderedSame }
        claude = isClaude ? .running : .none
    }
}
