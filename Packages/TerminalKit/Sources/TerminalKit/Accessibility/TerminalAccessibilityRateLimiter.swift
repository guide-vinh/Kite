/// At most one post per `interval` for one kind of accessibility notification (brief T15, ADR 0031 D8, spec
/// TE-A11Y-03). Pure: the view passes the time and schedules the trailing post itself.
///
/// The first change after a quiet interval posts at once (leading edge). A change within `interval` of the last post
/// schedules one trailing post at `lastPost + interval`, and later changes until it fires fold into it, so the last
/// change is never lost and posts are always at least `interval` apart.
struct TerminalAccessibilityRateLimiter: Sendable, Equatable {
    let interval: Duration
    /// When the last post was made.
    private(set) var lastPost: ContinuousClock.Instant?
    /// A trailing post is scheduled and has not fired yet.
    private(set) var isTrailingScheduled = false

    init(interval: Duration = TerminalKitTiming.accessibilityNotifyInterval) {
        self.interval = interval
    }

    /// A change happened at `now`.
    mutating func request(now: ContinuousClock.Instant) -> TerminalAccessibilityPostDecision {
        if isTrailingScheduled {
            return .wait
        }
        if let lastPost, now - lastPost < interval {
            isTrailingScheduled = true
            return .scheduleTrailing(after: interval - (now - lastPost))
        }
        lastPost = now
        return .postNow
    }

    /// The scheduled trailing post is being made at `now`.
    mutating func trailingDidFire(now: ContinuousClock.Instant) {
        isTrailingScheduled = false
        lastPost = now
    }
}
