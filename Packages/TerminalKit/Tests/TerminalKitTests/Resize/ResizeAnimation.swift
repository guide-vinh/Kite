import AppKit
@testable import TerminalKit

/// A sidebar-toggle-like animation for the hosted resize tests (brief 50-peer-x2b A4): 30 frame sizes, one per
/// ~10 ms, each a different grid, and the bound on PTY window-size changes it may cause.
@MainActor
enum ResizeAnimation {
    static let frameCount = 30
    static let frameInterval: Duration = .milliseconds(10)
    private static let startSize = NSSize(width: 600, height: 300)
    /// Wider than any test cell (the system monospaced font at the test size), so every step is a new grid.
    private static let widthStep: CGFloat = 20
    private static let heightStep: CGFloat = 10

    static var sizes: [NSSize] {
        (0 ..< frameCount).map { index in
            NSSize(
                width: startSize.width + widthStep * CGFloat(index),
                height: startSize.height + heightStep * CGFloat(index)
            )
        }
    }

    /// Applies every size with `apply`, a frame interval apart on `clock` (moved by hand, so no wall-clock sleep: the
    /// main actor may be busy with other tests for seconds per hop), and returns how long that took on the clock,
    /// from the first to the last size.
    static func run(on clock: ManualResizeClock, _ apply: (NSSize) -> Void) -> Duration {
        let start = clock.elapsed
        for (index, size) in sizes.enumerated() {
            if index > 0 {
                clock.advance(by: frameInterval)
            }
            apply(size)
        }
        return clock.elapsed - start
    }

    /// Sends are at least an interval apart, the first at the first size and the last at most an interval after the
    /// last size: ⌊elapsed / interval⌋ + 2 (5 for a 300 ms animation at 80 ms).
    static func maximumSends(over elapsed: Duration) -> Int {
        Int(elapsed / TerminalKitTiming.resizeCoalesceInterval) + 2
    }

    /// Longer than one interval, so the trailing send has fired.
    static let trailingSettle = TerminalKitTiming.resizeCoalesceInterval * 3
}
