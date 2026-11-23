import CoreKit
import Foundation
import os

/// An `AgentSessionFactsReading` with scripted facts per agent pid; records every read (process and folder).
final class FakeAgentSessionFactsReader: AgentSessionFactsReading {
    struct Read: Sendable, Equatable {
        let process: AgentProcessIdentity
        let workingDirectory: URL?
    }

    private struct State {
        var facts: [Int32: AgentSessionFacts] = [:]
        var reads: [Read] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// What `facts(for:workingDirectory:)` answers for the process with `pid`; `nil` removes it.
    func setFacts(_ facts: AgentSessionFacts?, pid: Int32) {
        state.withLock { $0.facts[pid] = facts }
    }

    var reads: [Read] {
        state.withLock(\.reads)
    }

    func facts(for process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentSessionFacts? {
        state.withLock { state in
            state.reads.append(Read(process: process, workingDirectory: workingDirectory))
            return state.facts[process.pid]
        }
    }
}
