import Foundation

/// A main-thread heartbeat (brief T17 M2, TE-PERF-02): a `Timer` on the main run loop every `interval` records the
/// largest gap between two of its fires, so a stall of the main thread shows as a gap far above the interval.
@MainActor
final class TermPerfHeartbeat {
    static let interval: Duration = .milliseconds(10)
    private let clock = ContinuousClock()
    private var timer: Timer?
    private var last: ContinuousClock.Instant?
    private(set) var largestGap: Duration = .zero
    private(set) var beats = 0

    func start() {
        last = clock.now
        let timer = Timer(timeInterval: TermPerfReport.seconds(Self.interval), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.beat()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func beat() {
        let now = clock.now
        if let last {
            largestGap = max(largestGap, now - last)
        }
        last = now
        beats += 1
    }
}
