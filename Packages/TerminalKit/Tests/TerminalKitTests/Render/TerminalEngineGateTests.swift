import Dispatch
import Foundation
import os
@testable import TerminalKit
import Testing

/// A feeder waits for prioritized engine callers (brief T17 round B2: the view never waits behind a stream of output
/// for the engine lock).
struct TerminalEngineGateTests {
    /// Long enough for a feeder thread that does not wait to get past the gate.
    static let settle: DispatchTimeInterval = .milliseconds(100)
    static let timeout: DispatchTimeInterval = .seconds(5)

    @Test func aFeederWithNoPrioritizedCallerPassesAtOnce() {
        let gate = TerminalEngineGate()
        gate.yieldToPrioritizedCallers()
        #expect(gate.prioritized { 7 } == 7)
    }

    @Test func aFeederWaitsUntilThePrioritizedCallerIsDone() {
        let gate = TerminalEngineGate()
        let inside = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let passed = DispatchSemaphore(value: 0)
        let feederPassed = OSAllocatedUnfairLock(initialState: false)
        DispatchQueue.global().async {
            gate.prioritized {
                inside.signal()
                release.wait()
            }
        }
        #expect(inside.wait(timeout: .now() + Self.timeout) == .success)
        DispatchQueue.global().async {
            gate.yieldToPrioritizedCallers()
            feederPassed.withLock { $0 = true }
            passed.signal()
        }
        #expect(passed.wait(timeout: .now() + Self.settle) == .timedOut)
        #expect(!feederPassed.withLock { $0 })
        release.signal()
        #expect(passed.wait(timeout: .now() + Self.timeout) == .success)
        #expect(feederPassed.withLock { $0 })
    }

    @Test func feedsAndFramesFromTwoThreadsLoseNothing() async {
        let rows = 5, lines = 500, frames = 200
        let engine = TerminalEngine(columns: 20, rows: rows)
        let feeder = Task.detached {
            for index in 0 ..< lines {
                engine.feed(Array("\(index)\r\n".utf8))
            }
        }
        for _ in 0 ..< frames {
            _ = engine.takeFrame()
            await Task.yield()
        }
        await feeder.value
        // The first rows − 1 line feeds move the cursor down; every other one scrolls a line into the scrollback.
        #expect(engine.scrollbackCount == lines - (rows - 1))
    }
}
