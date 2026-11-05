import AppKit
import OSLog
import SwiftUI

/// Moves the first divider of the enclosing `NSSplitView` (the split view whose leading column holds this view) to
/// `position`, as a divider drag does. `NavigationSplitView` has no API to set a column's width, and when a column's
/// limits change it returns the column to its last user-set width; a `setPosition(_:ofDividerAt:)` becomes that width
/// (brief 28b fix round 2). Place it, zero-sized, in the leading column's background.
struct SplitViewDividerPositioner: NSViewRepresentable {
    /// The requested leading column width; `nil` asks for nothing. Applied after the current update (once the split
    /// view has taken the column's new limits), limited to the room `trailingMinimum` leaves.
    let position: Double?
    /// The trailing column's minimum width.
    let trailingMinimum: Double
    let logger: Logger?
    /// Called once the request was applied: `true` when `position` fit, `false` when the split view was too narrow and
    /// the divider went only as far as the room allows (or no split view was found).
    let onApplied: (_ fitted: Bool) -> Void

    func makeNSView(context _: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context _: Context) {
        guard let position else {
            return
        }
        Task { @MainActor in
            onApplied(move(from: view, to: position))
        }
    }

    /// Moves the divider; returns whether `position` fit.
    @MainActor private func move(from view: NSView, to position: Double) -> Bool {
        var ancestor = view.superview
        while let candidate = ancestor, !((candidate as? NSSplitView)?.isVertical ?? false) {
            ancestor = candidate.superview
        }
        guard let split = ancestor as? NSSplitView else {
            logger?.debug("Split view divider: no enclosing split view, the column keeps its width")
            return false
        }
        let room = Double(split.bounds.width - split.dividerThickness) - trailingMinimum
        split.setPosition(CGFloat(min(position, room)), ofDividerAt: 0)
        return position <= room
    }
}
