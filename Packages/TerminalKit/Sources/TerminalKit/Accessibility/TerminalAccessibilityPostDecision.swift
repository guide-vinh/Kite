/// What `TerminalAccessibilityRateLimiter.request(now:)` tells the view to do with a change (brief T15).
enum TerminalAccessibilityPostDecision: Sendable, Equatable {
    /// Post now (the leading edge).
    case postNow
    /// Schedule the one trailing post, due after this delay.
    case scheduleTrailing(after: Duration)
    /// A trailing post is already scheduled; it will carry this change too.
    case wait
}
