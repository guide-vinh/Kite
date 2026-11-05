import Foundation
@testable import TerminalKit
import Testing

/// The main thread's CPU time for one cursor blink as the app pays it (brief T17 round B4): the blink timer's
/// callback, then the Core Animation commit that the main run loop's observer would run after it, which displays the
/// view's layer (`draw(_:)` into the layer's context, the layer's backing store update) and sends it to the render
/// server. Measured as thread CPU time over many cycles, so a busy machine (other threads, other processes) adds
/// little noise.
@MainActor
enum TermPerfBlinkCycle {
    /// Blink cycles per measurement (an even number: the cursor ends as it started).
    static let cycles = 200
    private static let millisecondsPerSecond = 1000.0

    /// Mean main-thread CPU milliseconds per blink of `view`.
    static func milliseconds(_ view: TerminalGridView) throws -> Double {
        turnRunLoop()
        let before = try #require(TermPerfThreadTimes.currentThreadSeconds())
        for _ in 0 ..< cycles {
            view.blinkTimerDidFire()
            turnRunLoop()
        }
        let after = try #require(TermPerfThreadTimes.currentThreadSeconds())
        return (after - before) * millisecondsPerSecond / Double(cycles)
    }

    /// One pass of the main run loop without waiting: its observers run as after a timer callback (AppKit's display
    /// cycle, then the Core Animation commit that displays the layer).
    private static func turnRunLoop() {
        RunLoop.main.run(mode: .default, before: .distantPast)
    }
}
