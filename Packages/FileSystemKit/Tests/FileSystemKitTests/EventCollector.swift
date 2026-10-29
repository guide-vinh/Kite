import CoreKit
import Foundation

/// Consumes a watcher stream in a task and keeps every event for assertions.
actor EventCollector {
    private(set) var events: [FileChangeEvent] = []
    private(set) var finished = false
    private var task: Task<Void, Never>?

    func start(_ stream: AsyncStream<FileChangeEvent>) {
        task = Task {
            for await event in stream {
                append(event)
            }
            markFinished()
        }
    }

    func cancel() {
        task?.cancel()
    }

    var allDirectories: Set<URL> {
        events.reduce(into: Set<URL>()) { $0.formUnion($1.directories) }
    }

    private func append(_ event: FileChangeEvent) {
        events.append(event)
    }

    private func markFinished() {
        finished = true
    }
}
