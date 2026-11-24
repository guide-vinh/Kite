import Foundation
import Observation
import os

/// Times a click's own path (brief 50-peer-f2): from the mouse-down until the event's handling returns, plus from the
/// start of the action it queued (its first Settings read after the handling) until the first visible result (the
/// watched state's change). The wait between the two, while the main actor runs other suites' work, is measured and
/// reported but not counted: a full app test run queues the main actor behind hundreds of parallel suites.
@MainActor
final class ClickPathTimer {
    struct Path {
        /// Mouse-down until the event's handling returned.
        let handling: TimeInterval
        /// Waiting for the main actor between the handling and the action.
        let queued: TimeInterval
        /// The action's start until the visible result.
        let action: TimeInterval

        /// The click path's own time.
        var own: TimeInterval {
            handling + action
        }

        /// Mouse-down until the visible result, the wait included.
        var total: TimeInterval {
            handling + queued + action
        }
    }

    private struct Stamps {
        var firstRead: TimeInterval?
        var result: TimeInterval?
    }

    private let settings: FakeSettingsStore
    private let stamps = OSAllocatedUnfairLock(initialState: Stamps())
    private var pressed: TimeInterval?
    private var handled: TimeInterval?

    /// `watched` reads the `@Observable` state whose first change is the visible result.
    init(settings: FakeSettingsStore, watched: () -> Void) {
        self.settings = settings
        let stamps = stamps
        withObservationTracking(watched) {
            let now = ProcessInfo.processInfo.systemUptime
            stamps.withLock { $0.result = $0.result ?? now }
        }
    }

    /// Runs `click` (the event's synchronous handling), then watches for the action's first Settings read.
    func click(_ click: () throws -> Void) rethrows {
        pressed = ProcessInfo.processInfo.systemUptime
        try click()
        handled = ProcessInfo.processInfo.systemUptime
        let stamps = stamps
        settings.observeReads { _ in
            let now = ProcessInfo.processInfo.systemUptime
            stamps.withLock { $0.firstRead = $0.firstRead ?? now }
        }
    }

    /// The path once the result came; `nil` before. A result inside the handling counts wholly as handling.
    var path: Path? {
        guard let pressed, let handled, let result = stamps.withLock({ $0.result }) else {
            return nil
        }
        settings.observeReads(nil)
        guard result > handled else {
            return Path(handling: result - pressed, queued: 0, action: 0)
        }
        let actionStart = min(stamps.withLock { $0.firstRead } ?? handled, result)
        return Path(handling: handled - pressed, queued: actionStart - handled, action: result - actionStart)
    }
}
