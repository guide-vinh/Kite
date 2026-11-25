import Foundation
import os
@testable import TerminalKit

/// Feeds one `SoakFixture` stream into a session on its own thread, the way the PTY reader does: each chunk goes to
/// the session's `KiteOutputPump.deliver` (engine feed, then replies), then the thread sleeps the chunk's pause. The
/// thread has the reader's quality of service (`PTYReader`). Stops at the next chunk after `stop()`.
final class SoakFeeder: Sendable {
    struct Counters: Sendable {
        var bytes = 0
        var chunks = 0
    }

    private struct State: Sendable {
        var counters = Counters()
        var stopRequested = false
        var finished = false
    }

    let kind: SoakFixture.Kind
    private let state = OSAllocatedUnfairLock(initialState: State())

    init(kind: SoakFixture.Kind) {
        self.kind = kind
    }

    var counters: Counters {
        state.withLock { $0.counters }
    }

    var isFinished: Bool {
        state.withLock { $0.finished }
    }

    func start(into pump: KiteOutputPump) {
        let thread = Thread { [self] in
            run(pump)
        }
        thread.name = "kite-soak-\(kind.rawValue)"
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    func stop() {
        state.withLock { $0.stopRequested = true }
    }

    private func run(_ pump: KiteOutputPump) {
        var fixture = SoakFixture(kind)
        while !state.withLock({ $0.stopRequested }) {
            let chunk = fixture.next()
            chunk.bytes.withUnsafeBytes { pump.deliver($0) }
            state.withLock { state in
                state.counters.bytes += chunk.bytes.count
                state.counters.chunks += 1
            }
            Thread.sleep(forTimeInterval: TermPerfReport.seconds(chunk.pause))
        }
        state.withLock { $0.finished = true }
    }
}
