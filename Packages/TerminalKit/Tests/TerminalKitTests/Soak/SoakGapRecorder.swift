import Foundation

/// A main-thread heartbeat for the soak (G10): a `Timer` on the main run loop every
/// `SoakConfiguration.heartbeatInterval`. A gap between two fires above `SoakConfiguration.gapThreshold` is counted
/// for the current sample interval and kept among the run's worst gaps (with the soak time it ended at).
@MainActor
final class SoakGapRecorder {
    struct Gap {
        var endedAt: Duration
        var length: Duration
    }

    struct Interval {
        var gapsOverThreshold = 0
        var largest: Duration = .zero
        var beats = 0
    }

    private let clock = ContinuousClock()
    private let origin: ContinuousClock.Instant
    private var timer: Timer?
    private var last: ContinuousClock.Instant?
    private var interval = Interval()
    private(set) var worst: [Gap] = []
    private(set) var totalOverThreshold = 0
    private(set) var largest: Duration = .zero

    init(origin: ContinuousClock.Instant) {
        self.origin = origin
    }

    func start() {
        last = clock.now
        let seconds = TermPerfReport.seconds(SoakConfiguration.heartbeatInterval)
        let timer = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in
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

    /// The interval since the last take, and a fresh one from now.
    func takeInterval() -> Interval {
        defer { interval = Interval() }
        return interval
    }

    private func beat() {
        let now = clock.now
        defer { last = now }
        interval.beats += 1
        guard let last else {
            return
        }
        let gap = now - last
        interval.largest = max(interval.largest, gap)
        largest = max(largest, gap)
        guard gap > SoakConfiguration.gapThreshold else {
            return
        }
        interval.gapsOverThreshold += 1
        totalOverThreshold += 1
        worst.append(Gap(endedAt: now - origin, length: gap))
        worst.sort { $0.length > $1.length }
        if worst.count > SoakConfiguration.worstGapsKept {
            worst.removeLast()
        }
    }
}
