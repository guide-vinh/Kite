import Foundation

/// Consumes a folder watch in a task and keeps the names of the changed folders.
actor FolderChangeCollector {
    private(set) var batches: [Set<String>] = []
    private(set) var isFinished = false
    private var task: Task<Void, Never>?

    var names: Set<String> {
        batches.reduce(into: []) { $0.formUnion($1) }
    }

    func start(_ stream: AsyncStream<Set<URL>>) {
        task = Task {
            for await changed in stream {
                batches.append(Set(changed.map(\.lastPathComponent)))
            }
            isFinished = true
        }
    }

    func clear() {
        batches = []
    }

    func cancel() {
        task?.cancel()
    }
}
