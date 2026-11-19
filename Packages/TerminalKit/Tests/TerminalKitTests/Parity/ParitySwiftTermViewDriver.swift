import AppKit
import SwiftTerm
@testable import TerminalKit
import Testing

/// SwiftTerm's view for the parity stream (brief KE-B): the real session view `KiteTerminalView`
/// (`SwiftTermAgentEngine`, never started, 120 × 40, 10 000 lines, Menlo 13, window at 2× that is never ordered on
/// screen). Per frame, SwiftTerm's own update path:
/// - `feed` = `KiteTerminalView.dataReceived(slice:)` (the pty path: kitty and agent OSC filters, SwiftTerm's parser,
///   selection keeping); SwiftTerm then queues `updateDisplay` on the main queue `1/60 s` later;
/// - `render` = the main thread's CPU while the test waits for that `updateDisplay` to run (it clears the terminal's
///   update range and marks the dirty rows with `setNeedsDisplay`; anything else queued on main in that window,
///   such as `KiteTerminalView`'s selection check, counts too, plus the test's own few wake-ups, see
///   `waitBaseline`), then `displayIfNeeded()`, which draws the dirty rects with SwiftTerm's `draw(_:)` into the
///   view's layer, as AppKit's display pass would.
@MainActor
final class ParitySwiftTermViewDriver {
    /// SwiftTerm's `queuePendingDisplay` delay is 16.67 ms.
    static let displayDelay: Duration = .milliseconds(17)
    static let pollStep: Duration = .milliseconds(1)
    static let frameTimeout: Duration = .seconds(2)
    static let baselineWaits = 20

    let agent: SwiftTermAgentEngine
    /// Frames whose `displayIfNeeded()` found the view marked dirty (so it drew).
    private(set) var drawnFrames = 0
    private(set) var timedOutFrames = 0
    private let clock = ContinuousClock()

    init() throws {
        agent = try SwiftTermAgentEngine(
            size: AgentEngineSize(
                columns: ParityStream.columns, rows: ParityStream.rows, scrollbackLines: ParityStream.scrollbackLines
            ),
            variant: .dark, fontName: AgentEngines.menloFontName
        )
    }

    /// One frame: returns (feed, render) in ms of main-thread CPU.
    func frame(_ chunk: [UInt8]) async throws -> (feed: Double, render: Double) {
        let start = ParityFrameTimes.threadMilliseconds()
        autoreleasepool {
            agent.terminalView.dataReceived(slice: chunk[...])
        }
        let fed = ParityFrameTimes.threadMilliseconds()
        try await waitForDisplayUpdate()
        if agent.terminalView.needsDisplay {
            drawnFrames += 1
        }
        autoreleasepool {
            agent.terminalView.displayIfNeeded()
        }
        return (fed - start, ParityFrameTimes.threadMilliseconds() - fed)
    }

    /// Waits until SwiftTerm's queued `updateDisplay` ran (it clears the update range).
    private func waitForDisplayUpdate() async throws {
        try await Task.sleep(for: Self.displayDelay)
        let start = clock.now
        while agent.terminal.getUpdateRange() != nil {
            guard clock.now - start < Self.frameTimeout else {
                timedOutFrames += 1
                return
            }
            try await Task.sleep(for: Self.pollStep)
        }
    }

    /// Main-thread CPU of one `displayDelay` wait with no output, ms (mean of `baselineWaits`): the part of
    /// `render` that is the test's own waiting.
    func waitBaseline() async throws -> Double {
        let start = ParityFrameTimes.threadMilliseconds()
        for _ in 0 ..< Self.baselineWaits {
            try await Task.sleep(for: Self.displayDelay)
        }
        return (ParityFrameTimes.threadMilliseconds() - start) / Double(Self.baselineWaits)
    }
}
