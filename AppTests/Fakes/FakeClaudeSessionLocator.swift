import CoreKit
import Foundation
import os

/// `ClaudeSessionLocating` answering a preset location (changeable between calls); counts the calls.
final class FakeClaudeSessionLocator: ClaudeSessionLocating {
    private let state: OSAllocatedUnfairLock<(location: ClaudeSessionLocation, calls: Int)>

    init(_ location: ClaudeSessionLocation) {
        state = OSAllocatedUnfairLock(initialState: (location, 0))
    }

    var calls: Int {
        state.withLock(\.calls)
    }

    func set(_ location: ClaudeSessionLocation) {
        state.withLock { $0.location = location }
    }

    func locate(_: AgentProcessIdentity) async -> ClaudeSessionLocation {
        state.withLock { state in
            state.calls += 1
            return state.location
        }
    }
}
