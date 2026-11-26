import Foundation

/// Sizes of the agent-turn row cue (`TerminalTurnCueView`, G7).
enum TerminalTurnCueLayout {
    /// Opacity of the accent tint over the row: strong enough to find at a glance in light and dark, light enough
    /// that the row's text stays readable through it.
    static let bandAlpha: CGFloat = 0.22
    /// `TerminalKitTiming.agentTurnCueFade` in seconds, for `NSAnimationContext`.
    static var fadeSeconds: TimeInterval {
        let components = TerminalKitTiming.agentTurnCueFade.components
        return TimeInterval(components.seconds) + TimeInterval(components.attoseconds) / attosecondsPerSecond
    }

    private static let attosecondsPerSecond: TimeInterval = 1e18
}
