import AppKit
@testable import Kite
import Testing

/// `SplitViewDividerPositioner` in a hosted split view: a request that does not fit is retried at the split view's
/// width changes until it fits (fix round M2-1).
@MainActor
struct SplitViewDividerPositionerTests {
    private static let tolerance: CGFloat = 1
    private static let height: CGFloat = 420
    private static let narrow: CGFloat = 640
    private static let between: CGFloat = 703
    private static let wide: CGFloat = 800
    private static let wider: CGFloat = 900
    /// Fits only in the wide window: the room is the width − divider − trailing minimum (639 − 300 at 640 pt).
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

    private func column(in window: NSWindow) -> CGFloat? {
        columnSplit(in: window)?.arrangedSubviews.first?.frame.width
    }

    private func resize(_ window: NSWindow, to width: CGFloat) {
        window.setContentSize(NSSize(width: width, height: Self.height))
        window.layoutIfNeeded()
    }

    /// A window at `narrow` whose request (`request`) was taken and did not fit.
    private func narrowWindowWithAPendingRequest(_ harness: DividerPositionerHarness) async throws -> NSWindow {
        let window = harness.makeWindow(size: NSSize(width: Self.narrow, height: Self.height))
        #expect(await Poll.until { column(in: window) != nil })
        harness.position = Self.request
        #expect(await Poll.until { harness.appliedCount == 1 })
        let clamped = try #require(column(in: window))
        #expect(clamped < CGFloat(Self.request) - Self.tolerance)
        return window
    }

    @Test func aRequestThatDoesNotFitIsAppliedOnceTheWindowHasWidenedToItsMinimum() async throws {
        let harness = DividerPositionerHarness()
        let window = try await narrowWindowWithAPendingRequest(harness)
        window.contentMinSize = NSSize(width: Self.wide, height: Self.height) // As the hosting controller raises it.
        resize(window, to: Self.between) // Still widening (below the minimum): the request stays pending.
        #expect((column(in: window) ?? 0) < CGFloat(Self.request) - Self.tolerance)
        resize(window, to: Self.wide)
        #expect(abs((column(in: window) ?? 0) - CGFloat(Self.request)) <= Self.tolerance)
        window.close()
    }

    @Test func aRequestStillTooNarrowOnceTheWindowHasWidenedIsDropped() async throws {
        let harness = DividerPositionerHarness()
        let window = try await narrowWindowWithAPendingRequest(harness)
        resize(window, to: Self.between) // At its minimum and still too narrow: dropped, the divider at the room.
        let room = Self.between - 1 - CGFloat(DividerPositionerHarness.trailingMinimum)
        let dropped = try #require(column(in: window))
        #expect(dropped <= room + Self.tolerance)
        resize(window, to: Self.wide) // A later resize does not apply the dropped request.
        #expect(abs((column(in: window) ?? 0) - dropped) <= Self.tolerance)
        window.close()
    }

    @Test func aRequestThatFitsIsAppliedAtOnceAndNotRetried() async throws {
        let harness = DividerPositionerHarness()
        let window = harness.makeWindow(size: NSSize(width: Self.wide, height: Self.height))
        #expect(await Poll.until { column(in: window) != nil })
        harness.position = Self.request
        #expect(await Poll.until { harness.appliedCount == 1 })
        #expect(abs((column(in: window) ?? 0) - CGFloat(Self.request)) <= Self.tolerance)
        let split = try #require(columnSplit(in: window))
        let moved = CGFloat(DividerPositionerHarness.columnIdeal)
        split.setPosition(moved, ofDividerAt: 0) // As a drag does.
        resize(window, to: Self.wider)
        #expect(abs((column(in: window) ?? 0) - moved) <= Self.tolerance)
        window.close()
    }

    @Test func aNewRequestReplacesAPendingOne() async {
        let harness = DividerPositionerHarness()
        let window = harness.makeWindow(size: NSSize(width: Self.narrow, height: Self.height))
        #expect(await Poll.until { column(in: window) != nil })
        harness.position = Self.request
        #expect(await Poll.until { harness.appliedCount == 1 })
        let replacement = DividerPositionerHarness.columnIdeal
        harness.position = replacement
        #expect(await Poll.until { harness.appliedCount == 2 })
        resize(window, to: Self.wide)
        #expect(abs((column(in: window) ?? 0) - CGFloat(replacement)) <= Self.tolerance)
        window.close()
    }
}
