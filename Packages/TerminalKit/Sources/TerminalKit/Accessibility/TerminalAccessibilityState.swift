import AppKit

/// The own terminal view's accessibility state (brief T15): the lazily built text, one rate limiter per notification
/// kind, the output announcer and the seams tests replace (VoiceOver running, posting, scheduling a trailing post).
@MainActor
struct TerminalAccessibilityState {
    typealias Poster = @MainActor (
        _ element: Any,
        _ notification: NSAccessibility.Notification,
        _ userInfo: [NSAccessibility.NotificationUserInfoKey: Any]?
    ) -> Void
    typealias Scheduler = @MainActor (_ delay: Duration, _ action: @escaping @MainActor @Sendable () -> Void) -> Void

    /// The text as last built; dropped whenever the view's drawing changes and rebuilt only when an assistive app
    /// asks (no per-frame cost).
    var text: TerminalAccessibilityText?
    var valueLimiter = TerminalAccessibilityRateLimiter()
    var selectionLimiter = TerminalAccessibilityRateLimiter()
    var announcementLimiter = TerminalAccessibilityRateLimiter()
    var announcer = TerminalAccessibilityAnnouncer()
    /// Whether VoiceOver runs. Output is announced (and collected) only then.
    var isVoiceOverRunning: @MainActor () -> Bool = { NSWorkspace.shared.isVoiceOverEnabled }
    /// Posts an accessibility notification.
    var post: Poster = { element, notification, userInfo in
        NSAccessibility.post(element: element, notification: notification, userInfo: userInfo)
    }

    /// Runs `action` on the main actor after `delay` (the trailing post).
    var schedule: Scheduler = { delay, action in
        Task { @MainActor in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return // cancelled: nothing cancels these tasks, so this is not reached in practice
            }
            action()
        }
    }
}
