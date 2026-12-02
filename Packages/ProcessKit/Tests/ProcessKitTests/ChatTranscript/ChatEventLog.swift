import CoreKit
import Foundation

/// Collects a chat transcript stream's events in a test, and waits for them with a deadline.
actor ChatEventLog {
    private(set) var events: [ChatTranscriptEvent] = []
    private(set) var finished = false
    private var consumer: Task<Void, Never>?

    /// How long a test waits for an event before it fails.
    static let deadline: Duration = .seconds(5)
    private static let pollInterval: Duration = .milliseconds(10)

    func consume(_ stream: AsyncStream<ChatTranscriptEvent>) {
        consumer = Task {
            for await event in stream {
                record(event)
            }
            markFinished()
        }
    }

    private func record(_ event: ChatTranscriptEvent) {
        events.append(event)
    }

    private func markFinished() {
        finished = true
    }

    /// Waits until `count` events arrived (or the stream ended); returns them.
    func waitFor(count: Int) async -> [ChatTranscriptEvent] {
        let end = ContinuousClock.now + Self.deadline
        while events.count < count, !finished, ContinuousClock.now < end {
            // `try?`: the sleep only fails when the test is cancelled; the deadline then ends the loop.
            try? await Task.sleep(for: Self.pollInterval)
        }
        return events
    }

    /// Waits until the stream ended.
    func waitForEnd() async -> Bool {
        let end = ContinuousClock.now + Self.deadline
        while !finished, ContinuousClock.now < end {
            // `try?`: as above.
            try? await Task.sleep(for: Self.pollInterval)
        }
        return finished
    }

    /// The deltas among the events.
    var deltas: [ChatTranscriptDelta] {
        events.compactMap { event in
            if case let .delta(delta) = event {
                return delta
            }
            return nil
        }
    }

    /// The items a view shows after applying every delta so far.
    var items: [ChatItem] {
        var items: [ChatItem] = []
        for delta in deltas {
            if delta.reset {
                items = delta.inserted
                continue
            }
            let removed = Set(delta.removed)
            items.removeAll { removed.contains($0.id) }
            for update in delta.updated {
                if let index = items.firstIndex(where: { $0.id == update.id }) {
                    items[index] = update
                }
            }
            items += delta.inserted
        }
        return items
    }

    /// Waits until the applied items have these ids (or the deadline); returns the ids.
    func waitForItems(_ ids: [ChatItem.ID]) async -> [ChatItem.ID] {
        let end = ContinuousClock.now + Self.deadline
        while items.map(\.id) != ids, ContinuousClock.now < end {
            // `try?`: as above.
            try? await Task.sleep(for: Self.pollInterval)
        }
        return items.map(\.id)
    }
}
