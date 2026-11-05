import AppKit
import Foundation

/// Stands in for the display link during the `cat` measurement (brief T17 M2): a main-run-loop timer at the main
/// screen's refresh rate calls `TermPerfSessionHost.presentFrame()`; after the first drawn frame for which
/// `condition` holds it records the instant and stops checking.
@MainActor
final class TermPerfFrameDriver {
    /// Used when the main screen does not report its refresh rate.
    static let fallbackFramesPerSecond = 60
    private let host: TermPerfSessionHost
    private let condition: @MainActor () -> Bool
    private let clock = ContinuousClock()
    private var timer: Timer?
    private(set) var matchedAt: ContinuousClock.Instant?
    private(set) var framesDrawn = 0
    /// The longest tick on main: taking the frame, drawing it and checking `condition`.
    private(set) var longestTick: Duration = .zero

    init(host: TermPerfSessionHost, condition: @escaping @MainActor () -> Bool) {
        self.host = host
        self.condition = condition
    }

    static var framesPerSecond: Int {
        let reported = NSScreen.main?.maximumFramesPerSecond ?? 0
        return reported > 0 ? reported : fallbackFramesPerSecond
    }

    func start() {
        let timer = Timer(timeInterval: 1 / Double(Self.framesPerSecond), repeats: true) { [weak self] _ in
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

    private func tick() {
        let start = clock.now
        defer { longestTick = max(longestTick, clock.now - start) }
        guard host.presentFrame() else {
            return
        }
        framesDrawn += 1
        if matchedAt == nil, condition() {
            matchedAt = clock.now
        }
    }
}
