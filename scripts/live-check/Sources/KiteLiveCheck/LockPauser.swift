import Foundation
import LiveCheckCore

/// Brief LC2-p5 item 4: while the screen is locked the run pauses (a blocking wait polling the session every
/// `Timing.lockPollInterval`, at most `Timing.lockPauseLimit`, `LockPausePolicy`). Reads the session only; touches no
/// setting and sends nothing. A signal cancels the wait (`CancellationError`).
@MainActor
struct LockPauser {
    let console: Console
    var policy = LockPausePolicy()

    /// `nil` when the session is usable (at once or after a pause); else the NOT RUN reason for the remaining checks.
    func waitForUnlock() async throws -> String? {
        let clock = ContinuousClock()
        let start = clock.now
        var announced = false
        while true {
            let session = SessionReader.current()
            switch policy.decide(sessionUsable: session.isUsable, elapsed: clock.now - start) {
            case .proceed:
                if announced {
                    console.line("screen unlocked after \(clock.now - start): resuming")
                }
                return nil
            case let .giveUp(reason):
                console.error("run pause ends: \(reason)")
                return reason
            case .wait:
                if !announced {
                    console.line("screen locked (\(session.summary)): pausing, polling every \(policy.poll), "
                        + "at most \(policy.limit)")
                    announced = true
                }
                try await Waiter.pause(policy.poll)
            }
        }
    }
}
