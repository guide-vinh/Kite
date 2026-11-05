import AppKit
@testable import TerminalKit

/// Replaces a grid view's accessibility seams (brief T15 tests): a fake clock (`currentTime`), a VoiceOver switch, a
/// recorder of posts and a queue of scheduled trailing posts that the test runs when it chooses.
@MainActor
final class AccessibilityProbe {
    private(set) var posts: [AccessibilityPost] = []
    private(set) var scheduledDelays: [Duration] = []
    private var scheduled: [@MainActor @Sendable () -> Void] = []
    var now = ContinuousClock.now
    var isVoiceOverRunning = false

    init(view: TerminalGridView) {
        view.currentTime = { [unowned self] in now }
        view.accessibility.isVoiceOverRunning = { [unowned self] in isVoiceOverRunning }
        view.accessibility.post = { [unowned self] _, notification, userInfo in
            posts.append(AccessibilityPost(
                notification: notification,
                announcement: userInfo?[.announcement] as? String,
                priority: userInfo?[.priority] as? Int
            ))
        }
        view.accessibility.schedule = { [unowned self] delay, action in
            scheduledDelays.append(delay)
            scheduled.append(action)
        }
    }

    /// Trailing posts scheduled and not yet run.
    var pendingCount: Int {
        scheduled.count
    }

    func advance(_ duration: Duration) {
        now += duration
    }

    /// Runs every scheduled trailing post (as their timers would fire), in order.
    func runScheduled() {
        let due = scheduled
        scheduled = []
        for action in due {
            action()
        }
    }

    func count(_ notification: NSAccessibility.Notification) -> Int {
        posts.count { $0.notification == notification }
    }

    var announcements: [String] {
        posts.compactMap(\.announcement)
    }
}
