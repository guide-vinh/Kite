import Foundation
import LiveCheckCore

/// Brief LC2-p5 item 5: while another app is frontmost, waits for the copy to be frontmost again (poll
/// `Timing.focusWaitPoll`, at most `Timing.focusWaitLimit`, `FocusWaitPolicy`). Reads the frontmost app only: it
/// never activates anything. A signal cancels the wait (`CancellationError`).
@MainActor
struct FocusWaiter {
    enum Result: Equatable {
        case frontmost
        case locked
        case gaveUp(String)
    }

    let gate: InputGate
    let console: Console
    var policy = FocusWaitPolicy()

    func waitForCopy() async throws -> Result {
        let clock = ContinuousClock()
        let start = clock.now
        var announced = false
        while true {
            let frontmost = gate.frontmostBundleID
            let decision = policy.decide(
                frontmostBundleID: frontmost, copyBundleID: gate.identity.bundleID,
                sessionUsable: SessionReader.current().isUsable, elapsed: clock.now - start
            )
            switch decision {
            case .proceed:
                if announced {
                    console.line("the copy is frontmost again after \(clock.now - start)")
                }
                return .frontmost
            case .locked:
                return .locked
            case let .giveUp(reason):
                console.line(reason)
                return .gaveUp(reason)
            case .wait:
                if !announced {
                    console.line("frontmost is \(frontmost ?? "none"), not the copy: waiting (poll \(policy.poll), "
                        + "at most \(policy.limit); nothing is activated)")
                    announced = true
                }
                try await Waiter.pause(policy.poll)
            }
        }
    }
}
