import AppKit
import Foundation

/// `TermPerfFrameDriver` for SwiftTerm (brief KE-B item 5): a main-run-loop timer at the main screen's refresh rate
/// draws what SwiftTerm marked dirty (`ParitySwiftTermSessionHost.presentFrame()`); at the first tick where SwiftTerm
/// has no output left to mark and `condition` holds it records the instant.
@MainActor
final class ParitySwiftTermFrameDriver {
    private let host: ParitySwiftTermSessionHost
    private let condition: @MainActor () -> Bool
    private let clock = ContinuousClock()
    private var timer: Timer?
    private(set) var matchedAt: ContinuousClock.Instant?
    private(set) var framesDrawn = 0
    /// The longest tick on main: drawing the frame and checking `condition`.
    private(set) var longestTick: Duration = .zero

    init(host: ParitySwiftTermSessionHost, condition: @escaping @MainActor () -> Bool) {
        self.host = host
        self.condition = condition
    }

    func start() {
        let interval = 1 / Double(TermPerfFrameDriver.framesPerSecond)
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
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
        if host.presentFrame() {
            framesDrawn += 1
        }
        // AppKit's own display pass may already have drawn (and cleared `needsDisplay`) in the same run loop turn as
        // SwiftTerm's `updateDisplay`, so the end point is the first tick after SwiftTerm marked its last output.
        if matchedAt == nil, !host.hasPendingUpdate, condition() {
            matchedAt = clock.now
        }
    }
}
