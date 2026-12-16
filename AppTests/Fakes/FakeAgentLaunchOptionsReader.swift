import CoreKit
import Foundation
import os

/// RCRESUME: answers set launch options per pid and counts its reads; RCRESUME2: answers a set pid file Remote Control
/// per pid.
final class FakeAgentLaunchOptionsReader: AgentLaunchOptionsReading {
    private struct State {
        var options: [Int32: AgentLaunchOptions] = [:]
        var sessions: [Int32: AgentSessionRemoteControl] = [:]
        var reads = 0
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var reads: Int {
        state.withLock(\.reads)
    }

    func set(_ options: AgentLaunchOptions, pid: Int32) {
        state.withLock { $0.options[pid] = options }
    }

    func setSession(_ session: AgentSessionRemoteControl, pid: Int32) {
        state.withLock { $0.sessions[pid] = session }
    }

    func sessionRemoteControl(of process: AgentProcessIdentity) async -> AgentSessionRemoteControl? {
        state.withLock { $0.sessions[process.pid] }
    }

    func launchOptions(of process: AgentProcessIdentity, workingDirectory _: URL?) async -> AgentLaunchOptions? {
        state.withLock { state in
            state.reads += 1
            return state.options[process.pid]
        }
    }
}
