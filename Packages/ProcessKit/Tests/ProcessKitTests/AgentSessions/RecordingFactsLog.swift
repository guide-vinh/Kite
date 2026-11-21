import os
@testable import ProcessKit

/// Keeps every event the reader logs, in order.
final class RecordingFactsLog: AgentSessionFactsLogging {
    private let recorded = OSAllocatedUnfairLock<[AgentSessionFactsEvent]>(initialState: [])

    var events: [AgentSessionFactsEvent] {
        recorded.withLock { $0 }
    }

    func record(_ event: AgentSessionFactsEvent) {
        recorded.withLock { $0.append(event) }
    }
}
