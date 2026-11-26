import AppKit
import Foundation

/// Stands in for the four views' display links during the soak (G10): one main-run-loop timer at the main screen's
/// refresh rate (`TermPerfFrameDriver.framesPerSecond`) takes and draws each host's frame
/// (`TermPerfSessionHost.presentFrame`). Records the frames drawn and the longest tick of each sample interval.
/// Opt-in with the rest of the soak (`SoakConfiguration.isEnabled`).
@MainActor
final class SoakFrameDriver {
    struct Interval {
        var frames = 0
        var longestTick: Duration = .zero
        /// The longest `presentFrame` of each host, in the hosts' order.
        var longestFrames: [Duration] = []
    }

    private let hosts: [TermPerfSessionHost]
    private let clock = ContinuousClock()
    private var timer: Timer?
    private var interval = Interval()
    private(set) var totalFrames = 0
    private(set) var longestTick: Duration = .zero

    init(hosts: [TermPerfSessionHost]) {
        self.hosts = hosts
        interval.longestFrames = hosts.map { _ in .zero }
    }

    func start() {
        let seconds = 1 / Double(TermPerfFrameDriver.framesPerSecond)
        let timer = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func takeInterval() -> Interval {
        defer { interval = Interval(longestFrames: hosts.map { _ in .zero }) }
        return interval
    }

    private func tick() {
        let start = clock.now
        for (index, host) in hosts.enumerated() {
            let frameStart = clock.now
            guard host.presentFrame() else {
                continue
            }
            interval.frames += 1
            totalFrames += 1
            interval.longestFrames[index] = max(interval.longestFrames[index], clock.now - frameStart)
        }
        let tick = clock.now - start
        interval.longestTick = max(interval.longestTick, tick)
        longestTick = max(longestTick, tick)
    }
}
