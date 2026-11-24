import Foundation

/// Named durations of the tool (seconds).
public enum Timing {
    /// AX poll interval while timing a click.
    public static let pollInterval = 0.002
    /// Longest wait for a click's result before it counts as "no result".
    public static let resultTimeout = 1.5
    /// Pause between steps so the copy settles (animations: popup 160 ms in, 120 ms out).
    public static let settle = 0.4
    public static let shortSettle = 0.15
    /// Hover before a click (general hover rule: 1 s) and one step of the fast sweep (R1: 80 ms).
    public static let hoverHold = 1.0
    public static let sweepStep = 0.08
    /// Click right after Esc in L4 (plan: within 50 ms).
    public static let clickAfterEsc = 0.03
    /// Click on a card during its appear animation (P3: 160 ms).
    public static let clickDuringAppear = 0.05
    /// Between repeated clicks in L5 (no pointer move).
    public static let repeatGap = 0.5
    /// Title rewrite period of the L5 script (plan: 300 ms), as the shell's `sleep` argument.
    public static let titleRewriteSeconds = "0.3"
    /// The L10 fixture's post-checkout hook holds the branch switch this long.
    public static let heldSwitchSeconds = 3
    /// A person's normal pace between clicks on successive rows (L15).
    public static let normalPace = 0.6
    /// Waits for slower things: launch, project open, git end, AI tool probe, commit.
    public static let launchTimeout = 20.0
    public static let projectOpenTimeout = 15.0
    public static let gitTimeout = 10.0
    public static let probeTimeout = 10.0
    /// Pause after a focus loss before the next check reactivates the copy once.
    public static let afterFocusLoss = 5.0
    /// Quit by PID: wait this long before a force quit.
    public static let quitTimeout = 5.0
    /// "Stays closed": look again this long after.
    public static let staysClosed = 0.5
    /// Fixture git and shell steps.
    public static let processTimeout = 120.0
}
