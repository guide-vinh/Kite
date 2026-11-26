import Foundation
import LiveCheckCore

/// Measures one project switch from the posted input event (`start`, read just before posting) to the first
/// Accessibility-observable state of the target, polled every `Timing.switchPollInterval` (≤ 5 ms):
/// - `title`: the front window's title is the target's name (a cheap read);
/// - `content`: in addition the target's rail tile says "current project" and the window's Kite terminal shows the
///   target's ticker lines (`V1-<name> <n>`). This is the decisive number; it includes the AX reads (`readCost`).
/// Not included: drawing (the pixels on screen are not observable by AX) and the compositor's frame.
@MainActor
struct V1SwitchProbe {
    struct Result {
        let title: Duration?
        let content: Duration?
        let readCost: Duration
    }

    let workspace: V1Workspace

    func measure(target: String, since start: ContinuousClock.Instant) async throws -> Result {
        let clock = ContinuousClock()
        let deadline = start.advanced(by: Timing.switchTimeout)
        var title: Duration?
        var readCost = Duration.zero
        while clock.now < deadline {
            if title == nil, workspace.frontWindow?.title == target {
                title = clock.now - start
            }
            if title != nil {
                let before = clock.now
                let arrived = contentShows(target)
                readCost = clock.now - before
                if arrived {
                    return Result(title: title, content: clock.now - start, readCost: readCost)
                }
            }
            try await Task.sleep(for: Timing.switchPollInterval)
        }
        return Result(title: title, content: nil, readCost: readCost)
    }

    private func contentShows(_ target: String) -> Bool {
        guard let window = workspace.frontWindow, window.title == target,
              workspace.tileState(target, in: window)?.isCurrent == true,
              let text = workspace.terminal(in: window)?.valueText
        else { return false }
        return V1Ticker.lastCount(in: text, tag: target) != nil
    }
}
