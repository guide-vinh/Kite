import Foundation
import Testing

/// One idle measurement window (brief T17 M8, round B4): this process's CPU time (`getrusage`, every thread), its
/// wake-ups and the CPU time per thread name over a `Task.sleep` of the given length on the main actor.
@MainActor
struct TermPerfIdleWindow {
    /// The process's CPU over the window, in % of one core.
    var percent: Double
    /// Process wake-ups per second over the window.
    var wakeupsPerSecond: Double
    /// CPU time per thread name over the window, largest first.
    var threads: [TermPerfThreadTimes.Use]
    /// Wall time of the window, s.
    var wall: Double

    private static let percentFactor = 100.0

    /// Sleeps `duration` on the main actor and measures the process meanwhile.
    static func measure(for duration: Duration) async throws -> TermPerfIdleWindow {
        let clock = ContinuousClock()
        let threadsBefore = TermPerfThreadTimes.snapshot()
        let wakeupsBefore = try #require(TermPerfCPUTime.processWakeups())
        let start = clock.now
        let cpuBefore = try #require(TermPerfCPUTime.processSeconds())
        try await Task.sleep(for: duration)
        let wall = TermPerfReport.seconds(clock.now - start)
        let cpuAfter = try #require(TermPerfCPUTime.processSeconds())
        let wakeupsAfter = try #require(TermPerfCPUTime.processWakeups())
        let threadsAfter = TermPerfThreadTimes.snapshot()
        return TermPerfIdleWindow(
            percent: (cpuAfter - cpuBefore) / wall * percentFactor,
            wakeupsPerSecond: Double(wakeupsAfter - wakeupsBefore) / wall,
            threads: TermPerfThreadTimes.delta(from: threadsBefore, to: threadsAfter),
            wall: wall
        )
    }
}
