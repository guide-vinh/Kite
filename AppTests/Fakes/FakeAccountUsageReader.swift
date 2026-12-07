import CoreKit
import os

/// An `AccountUsageReading` with a scripted answer; counts its reads.
final class FakeAccountUsageReader: AccountUsageReading {
    private struct State {
        var usage: [AgentToolKind: AccountUsage]
        var reads = 0
    }

    private let state: OSAllocatedUnfairLock<State>

    init(_ usage: [AgentToolKind: AccountUsage] = [:]) {
        state = OSAllocatedUnfairLock(initialState: State(usage: usage))
    }

    func setUsage(_ usage: [AgentToolKind: AccountUsage]) {
        state.withLock { $0.usage = usage }
    }

    var reads: Int {
        state.withLock(\.reads)
    }

    func usage() async -> [AgentToolKind: AccountUsage] {
        state.withLock { state in
            state.reads += 1
            return state.usage
        }
    }
}
