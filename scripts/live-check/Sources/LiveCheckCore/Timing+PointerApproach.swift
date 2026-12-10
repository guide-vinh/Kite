import Foundation

/// Durations of a real-pointer click's approach (`PointerApproach`, F1HARNESS).
public extension Timing {
    /// The pause between two moves of the approach (as `HostedHand.press`).
    static let pointerApproachGap: Duration = .milliseconds(40)
}
