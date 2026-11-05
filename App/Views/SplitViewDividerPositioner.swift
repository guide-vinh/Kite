import AppKit
import OSLog
import SwiftUI

/// Moves the first divider of the enclosing `NSSplitView` (the split view whose leading column holds this view) to
/// `position`, as a divider drag does. `NavigationSplitView` has no API to set a column's width, and when a column's
/// limits change it returns the column to its last user-set width; a `setPosition(_:ofDividerAt:)` becomes that width
/// (brief 28b fix round 2). Place it, zero-sized, in the leading column's background.
///
/// A request that does not fit (the split view is still too narrow, e.g. while the window widens to its new minimum
/// width) moves the divider as far as the room allows and is asked again at each width change of the split view
/// (`SplitViewWidthRetry`) until it fits. It is dropped when it still does not fit once the widening is over (the
/// split view is no wider than the window and the window is at least its minimum width), or when a new request
/// replaces it. The retry follows the split view's own frame, not a SwiftUI width: SwiftUI lays the content out at
/// the new minimum width (and reports it) before AppKit has raised the window's minimum and widened it, and the split
/// view can widen in steps (fix round M2-1).
///
/// While the column is hidden (`isColumnShown` false) the divider is not moved: AppKit's `setPosition` would open the
/// collapsed column until SwiftUI collapses it again. The request is held (`SplitViewDividerRequests`) and applied
/// when the column is shown (fix round M2-2).
struct SplitViewDividerPositioner: NSViewRepresentable {
    /// The requested leading column width; `nil` asks for nothing. Applied after the current update (once the split
    /// view has taken the column's new limits), limited to the room `trailingMinimum` leaves.
    let position: Double?
    /// The trailing column's minimum width.
    let trailingMinimum: Double
    /// Whether the column is shown; a request made while it is hidden is applied when it is shown again.
    let isColumnShown: Bool
    let logger: Logger?
    /// Called once the request was taken (applied, left to the retry, or held while the column is hidden), so the
    /// caller can clear it.
    let onApplied: () -> Void

    func makeCoordinator() -> SplitViewDividerRequests {
        SplitViewDividerRequests()
    }

    func makeNSView(context _: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        let requests = context.coordinator
        guard isColumnShown else {
            requests.hold(position)
            if position != nil {
                Task { @MainActor in onApplied() } // Taken (held): the caller clears it after this update.
            }
            return
        }
        let held = requests.takeHeld()
        guard let request = position ?? held else {
            return
        }
        let isNewRequest = position != nil
        Task { @MainActor in
            requests.retry.cancel()
            requests.moved = request
            if let shortfall = move(from: view, to: request) {
                requests.retry.retry(shortfall.split, from: shortfall.width) {
                    retryIsDone(from: view, to: request)
                }
            }
            if isNewRequest {
                onApplied()
            }
        }
    }

    /// One retry of a request that did not fit: `true` once it fits, or once the widening is over and it still does
    /// not fit (dropped); `false` while the split view or the window may still widen.
    @MainActor private func retryIsDone(from view: NSView, to position: Double) -> Bool {
        guard let shortfall = move(from: view, to: position) else {
            return true
        }
        if let window = shortfall.split.window {
            let windowWidth = window.contentLayoutRect.width
            // Wider than the window: SwiftUI already lays the content out wider than AppKit has made the window yet.
            guard shortfall.width <= windowWidth, windowWidth >= window.contentMinSize.width else {
                return false
            }
        }
        logger?.debug("Split view divider: too narrow once the window has widened, request dropped")
        return true
    }

    static func dismantleNSView(_: NSView, coordinator: SplitViewDividerRequests) {
        coordinator.cancel()
    }

    /// Moves the divider; returns the split view and the width the room was measured at when `position` did not fit
    /// (the divider went only as far as the room allows), `nil` when it fit or no split view was found.
    @MainActor private func move(from view: NSView, to position: Double) -> (split: NSSplitView, width: CGFloat)? {
        var ancestor = view.superview
        while let candidate = ancestor, !((candidate as? NSSplitView)?.isVertical ?? false) {
            ancestor = candidate.superview
        }
        guard let split = ancestor as? NSSplitView else {
            logger?.debug("Split view divider: no enclosing split view, the column keeps its width")
            return nil
        }
        let width = split.frame.width
        let room = Double(width - split.dividerThickness) - trailingMinimum
        split.setPosition(CGFloat(min(position, room)), ofDividerAt: 0)
        return position <= room ? nil : (split, width)
    }
}
