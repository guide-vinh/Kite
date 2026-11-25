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
        var idReads: [Read] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// What `facts(for:workingDirectory:)` answers for the process with `pid`; `nil` removes it.
    func setFacts(_ facts: AgentSessionFacts?, pid: Int32) {
        state.withLock { $0.facts[pid] = facts }
    }

    var reads: [Read] {
        state.withLock(\.reads)
    }

    /// The `sessionID(for:workingDirectory:)` reads (G4), apart from the facts reads.
    var idReads: [Read] {
        state.withLock(\.idReads)
    }

    func facts(for process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentSessionFacts? {
        state.withLock { state in
            state.reads.append(Read(process: process, workingDirectory: workingDirectory))
            return state.facts[process.pid]
        }
    }

    /// The scripted facts' `sessionID` for the process with that pid.
    func sessionID(for process: AgentProcessIdentity, workingDirectory: URL?) async -> String? {
        state.withLock { state in
            state.idReads.append(Read(process: process, workingDirectory: workingDirectory))
            return state.facts[process.pid]?.sessionID
        }
    }
}
