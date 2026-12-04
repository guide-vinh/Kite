import Foundation

/// HUB.dash (HUBV2).
extension Timing {
    /// How long the dashboard may take to show or hide, and the stub to quit by its cue.
    public static let hubDashWait: Duration = .seconds(15)
    /// Answer in Coordinator with the coordinator not running: the launch, the stub's start and the app's own wait
    /// for Claude Code there (`Timing.hubHandoffAgentWait`, 30 s), plus margin.
    public static let hubDashDraftWait: Duration = .seconds(45)
}

/// HUB.dash (HUBV2).
extension Limits {
    /// ⌃⌥⌘D presses to reach a wanted panel state (the seeded hidden state may not apply).
    public static let hubDashToggleAttempts = 2
    /// The cue sequence that quits the stub (the echo cue is 1).
    public static let hubDashQuitSequence = 2
    /// The coordinator tab's last lines with text quoted when the draft is not seen.
    public static let hubDashShownLines = 4
}
