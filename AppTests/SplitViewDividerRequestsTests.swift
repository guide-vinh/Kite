import AppKit
@testable import Kite
import Testing

/// `SplitViewDividerRequests` holds a request while the column is hidden (fix round M2-2).
@MainActor
struct SplitViewDividerRequestsTests {
    private static let narrow = NSRect(x: 0, y: 0, width: 640, height: 420)
    private static let wide = NSRect(x: 0, y: 0, width: 800, height: 420)
    private static let first: Double = 473
    private static let second: Double = 313

    @Test func holdsARequestUntilItIsTaken() {
        let requests = SplitViewDividerRequests()
        requests.hold(Self.first)
        requests.hold(Self.second) // The latest request wins.
        requests.hold(nil) // An update without a request keeps it.
        #expect(requests.takeHeld() == Self.second)
        #expect(requests.takeHeld() == nil)
    }

    @Test func hidingStopsAPendingRetryAndHoldsItsRequest() {
        let split = NSSplitView(frame: Self.narrow)
        let requests = SplitViewDividerRequests()
        var attempts = 0
        requests.moved = Self.first
        requests.retry.retry(split, from: Self.narrow.width) {
            attempts += 1
            return false
        }
        requests.hold(nil)
        #expect(!requests.retry.isPending)
        split.frame = Self.wide // The stopped retry does not move the divider of the hidden column.
        #expect(attempts == 0)
        #expect(requests.takeHeld() == Self.first)
    }

    @Test func withoutAPendingRetryHidingHoldsNothing() {
        let requests = SplitViewDividerRequests()
        requests.moved = Self.first // Applied and fitted: nothing left to apply.
        requests.hold(nil)
        #expect(requests.takeHeld() == nil)
    }

    @Test func cancelDropsTheHeldRequest() {
        let requests = SplitViewDividerRequests()
        requests.hold(Self.first)
        requests.cancel()
        #expect(requests.takeHeld() == nil)
    }
}
