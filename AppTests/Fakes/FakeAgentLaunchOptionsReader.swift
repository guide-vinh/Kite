import CoreKit
import Foundation
import os

/// RCRESUME: answers set launch options per pid and counts its reads.
final class FakeAgentLaunchOptionsReader: AgentLaunchOptionsReading {
    private let state = OSAllocatedUnfairLock<(options: [Int32: AgentLaunchOptions], reads: Int)>(
        initialState: ([:], 0)
    )

    var reads: Int {
        state.withLock(\.reads)
    }

    func set(_ options: AgentLaunchOptions, pid: Int32) {
        state.withLock { $0.options[pid] = options }
    }

    func launchOptions(of process: AgentProcessIdentity, workingDirectory _: URL?) async -> AgentLaunchOptions? {
        state.withLock { state in
            state.reads += 1
            return state.options[process.pid]
        }
    }
}
