import Foundation

/// Durations of the V1 checks (no V1 file waits with a literal).
public extension Timing {
    /// V1.switch8: the bound of one project switch (V1-stable Acceptance 3).
    static let switchBound: Duration = .milliseconds(100)
    /// V1.switch8: poll interval of the switch measurement (brief: at most 5 ms).
    static let switchPollInterval: Duration = .milliseconds(2)
    /// V1.switch8: how long one switch may take before it counts as not arrived.
    static let switchTimeout: Duration = .seconds(3)
    /// V1.perf: poll interval of the launch measurement (first AX window).
    static let launchPollInterval: Duration = .milliseconds(5)
    /// V1.perf: the cold-launch bound (V1-stable Acceptance 4, CLAUDE.md §7).
    static let launchBound: Duration = .seconds(1)
    /// Until a project opened in the copy shows its tile as current and its terminal.
    static let projectOpenTimeout: Duration = .seconds(15)
    /// Until a typed shell command shows its output in the terminal's text.
    static let terminalOutputTimeout: Duration = .seconds(10)
    /// V1.switch8: time the tickers run in the background before switching back, so their counts must advance.
    static let backgroundRun: Duration = .seconds(3)
    /// V1.switch8: the bell command's `sleep` before `printf '\a'` (shell argument, seconds) and the wait for it.
    static let bellDelayArgument = "2"
    static let bellWait: Duration = .seconds(8)
    /// V1.claude: until Claude Code's interface shows, and until it exited after Escape / ⌃C.
    static let claudeStartTimeout: Duration = .seconds(30)
    static let claudeExitTimeout: Duration = .seconds(10)
    /// V1.claude: between the two ⌃C that quit Claude Code's main interface.
    static let claudeInterruptGap: Duration = .milliseconds(500)
    /// V1.claude upper bound; V1.replay upper bound (builds TerminalKit's tests); V1.switch8 / V1.perf bounds.
    static let claudeCheckTimeout: Duration = .seconds(180)
    static let replayTimeout: Duration = .seconds(30 * 60)
    static let switchCheckTimeout: Duration = .seconds(600)
    static let perfCheckTimeout: Duration = .seconds(600)
    /// V1.soak: the soak's output loop sleeps this long between lines (shell argument, seconds).
    static let soakLineIntervalArgument = "0.05"
    /// V1.perf: how far back `log show` reads the copy's launch line, in seconds.
    static let launchLogLookbackSeconds = 120
    /// V1.switch8: how far back `log show` reads the copy's rail-switch lines, in seconds.
    static let switchLogLookbackSeconds = 900
    /// V1.perf: after the 20 tabs are open, before the memory reading.
    static let memorySettle: Duration = .seconds(10)
}
