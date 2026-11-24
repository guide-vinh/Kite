/// Durations of the session baseline and the "This session" list (G2, FR-GIT-21).
extension Timing {
    /// The longest New AI Session's typed command waits for the tab's baseline snapshot. A slower snapshot lets the
    /// command go and is marked "taken after the start"; a snapshot of a normal repository answers well within it.
    static let sessionBaselineHoldLimit: Duration = .seconds(2)
}
