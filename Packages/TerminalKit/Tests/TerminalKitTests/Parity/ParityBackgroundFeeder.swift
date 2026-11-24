import Foundation
import os
@testable import TerminalKit

/// Feeds the parity frames into a `TerminalEngine` on a thread of its own, back to back, as the PTY pump's reader
/// thread does (brief KE-D item 4), while the main thread takes frames. Per `feed` call it records the wall time
/// (`ContinuousClock`, so a wait for the engine lock counts) and the feeding thread's own CPU time
/// (`TermPerfThreadTimes.currentThreadSeconds`, so a copy-on-write duplicate of the screen counts, a lock wait not).
final class ParityBackgroundFeeder: Sendable {
    struct Times: Sendable {
        var wall: [Double] = []
        var cpu: [Double] = []
        var isDone = false
    }

    private static let millisecondsPerSecond = 1000.0
    private let engine: TerminalEngine
    private let frames: [[UInt8]]
    private let state = OSAllocatedUnfairLock(initialState: Times())

    init(engine: TerminalEngine, frames: [[UInt8]]) {
        self.engine = engine
        self.frames = frames
    }

    /// Starts the feeding thread.
    func start() {
        Thread.detachNewThread { [self] in
            feedAll()
        }
    }

    var isDone: Bool {
        state.withLock { $0.isDone }
    }

    /// The times so far (all of them once `isDone`).
    var times: Times {
        state.withLock { $0 }
    }

    private func feedAll() {
        var times = Times()
        times.wall.reserveCapacity(frames.count)
        times.cpu.reserveCapacity(frames.count)
        let clock = ContinuousClock()
        for frame in frames {
            let cpuStart = TermPerfThreadTimes.currentThreadSeconds() ?? 0
            let start = clock.now
            engine.feed(frame)
            let wall = TermPerfReport.milliseconds(clock.now - start)
            let cpu = ((TermPerfThreadTimes.currentThreadSeconds() ?? 0) - cpuStart) * Self.millisecondsPerSecond
            times.wall.append(wall)
            times.cpu.append(cpu)
        }
        times.isDone = true
        let finished = times
        state.withLock { $0 = finished }
    }
}
