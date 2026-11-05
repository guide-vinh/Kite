import AppKit

/// Retries an attempt at the width changes of a split view's own (AppKit) frame (`NSView.frameDidChangeNotification`)
/// until the attempt says it is done. `SplitViewDividerPositioner` uses it for a divider request that did not fit:
/// SwiftUI may already report the window's new minimum width before AppKit has widened the window and the split view
/// (which can widen in more than one step), so a SwiftUI width change is no signal that the split view has the room
/// yet; the split view's frame is (fix round M2-1).
@MainActor
final class SplitViewWidthRetry: NSObject {
    private weak var split: NSSplitView?
    private var width: CGFloat = 0
    private var attempt: (() -> Bool)?

    /// Whether an attempt is still retried.
    var isPending: Bool {
        attempt != nil
    }

    /// Calls `attempt` each time `split`'s width differs from the last width seen, starting from `width` (the width
    /// the caller measured; when it already differs, e.g. it changed during the caller's divider move, `attempt` runs
    /// at once), until `attempt` returns `true` (done) or `cancel()`. Replaces a pending retry.
    func retry(_ split: NSSplitView, from width: CGFloat, attempt: @escaping () -> Bool) {
        cancel()
        self.split = split
        self.width = width
        self.attempt = attempt
        NotificationCenter.default.addObserver(
            self, selector: #selector(splitFrameDidChange(_:)), name: NSView.frameDidChangeNotification, object: split
        )
        attemptIfWidthChanged()
    }

    /// Drops a pending retry (a new request replaces it).
    func cancel() {
        if let split {
            NotificationCenter.default.removeObserver(self, name: NSView.frameDidChangeNotification, object: split)
        }
        split = nil
        attempt = nil
    }

    @objc private func splitFrameDidChange(_: Notification) {
        attemptIfWidthChanged()
    }

    private func attemptIfWidthChanged() {
        guard let split, split.frame.width != width, let attempt else {
            return
        }
        width = split.frame.width // Before the attempt: its divider move may change the width again (re-entrant).
        if attempt() {
            cancel()
        }
    }
}
