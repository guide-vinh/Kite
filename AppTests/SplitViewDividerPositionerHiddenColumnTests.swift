import AppKit
@testable import Kite
import Testing

/// `SplitViewDividerPositioner` while its column is hidden (fix round M2-2): a request does not move the divider of
/// the collapsed column (AppKit's `setPosition` would open it) and is applied once the column is shown again.
@MainActor
struct SplitViewDividerPositionerHiddenColumnTests {
    private static let tolerance: CGFloat = 1
    private static let size = NSSize(width: 900, height: 420)
    /// Fits the window: the room is the width − divider − trailing minimum (899 − 300).
    private static let request: Double = 473

    private func columnSplit(in window: NSWindow) -> NSSplitView? {
        window.layoutIfNeeded()
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let split = view as? NSSplitView, split.isVertical, split.arrangedSubviews.count > 1 {
                return split
            }
            pending += view.subviews
        }
        return nil
    }

    /// Whether the leading column is collapsed; `nil` while the window has no split view.
    private func isCollapsed(in window: NSWindow) -> Bool? {
        guard let split = columnSplit(in: window), let column = split.arrangedSubviews.first else {
            return nil
        }
        return split.isSubviewCollapsed(column)
    }

    private func column(in window: NSWindow) -> CGFloat? {
        columnSplit(in: window)?.arrangedSubviews.first?.frame.width
    }

    @Test func aRequestWhileTheColumnIsHiddenKeepsItCollapsedAndIsAppliedWhenShown() async {
        let harness = DividerPositionerHarness()
        let window = harness.makeWindow(size: Self.size)
        #expect(await Poll.until { isCollapsed(in: window) == false })
        harness.columnVisibility = .detailOnly
        #expect(await Poll.until { isCollapsed(in: window) == true }, "the column did not collapse")
        var collapsedWhenTaken: Bool?
        harness.onRequestApplied = { collapsedWhenTaken = isCollapsed(in: window) }
        harness.position = Self.request
        #expect(await Poll.until { harness.appliedCount == 1 })
        // Read inside the positioner's callback, right after it took the request: no later re-collapse hides a move.
        #expect(collapsedWhenTaken == true, "the hidden column opened when the request was taken")
        #expect(isCollapsed(in: window) == true)
        harness.columnVisibility = .all
        let shown = await Poll.until {
            isCollapsed(in: window) == false && abs((column(in: window) ?? 0) - CGFloat(Self.request)) <= Self.tolerance
        }
        #expect(shown, "column \(String(describing: column(in: window))), expected \(Self.request)")
        window.close()
    }
}
