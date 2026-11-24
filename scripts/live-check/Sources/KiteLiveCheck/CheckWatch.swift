import Foundation
import LiveCheckCore

/// Runs beside every check (brief LC2-p5 items 2 and 4) until the check ends: reads the session every
/// `Timing.lockWatchInterval` (a lock throws `CheckInterrupted(.interruption(.screenLocked))`) and samples the copy's
/// process tree every `Timing.networkWatchInterval` (a socket throws `CheckInterrupted(.network)`). Read-only: sends
/// nothing and needs no focus.
@MainActor
struct CheckWatch {
    let context: CheckContext

    func watch() async throws -> CheckOutcome {
        let clock = ContinuousClock()
        var lastSample = clock.now
        while true {
            try await Waiter.pause(Timing.lockWatchInterval)
            guard SessionReader.current().isUsable else {
                context.log("watch: \(SessionLockState.lockedReason)")
                throw CheckInterrupted(kind: .interruption(.screenLocked))
            }
            guard clock.now - lastSample >= Timing.networkWatchInterval, context.copyIsAlive else { continue }
            lastSample = clock.now
            let reading = await NetworkProbe(tools: context.tools).sample(pid: context.pid)
            if let violation = NetworkAssert.violation(reading) {
                context.log("watch: \(violation)")
                throw CheckInterrupted(kind: .network(violation))
            }
        }
    }
}
