import AppKit
import Observation

/// Drives `SplitViewDividerPositioner` requests in a hosted split view (`DividerPositionerHarnessView`, fix round
/// M2-1): `position` is the request, `appliedCount` counts the positioner's callbacks (each clears the request, as
/// `WorkspaceSplitView` does).
@MainActor
@Observable
final class DividerPositionerHarness {
    static let trailingMinimum: Double = 300
    static let columnMinimum: Double = 100
    static let columnIdeal: Double = 200
    static let columnMaximum: Double = 600

    var position: Double?
    private(set) var appliedCount = 0

    /// A fixed-size window (it keeps `size` until the test resizes it) showing the split view.
    func makeWindow(size: NSSize) -> NSWindow {
        HostingWindowFactory.makeWindow(
            with: DividerPositionerHarnessView(harness: self), size: size, appearance: .aqua
        )
    }

    func requestApplied() {
        position = nil
        appliedCount += 1
    }
}
