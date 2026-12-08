import CoreKit

/// The file system events that arrived while an earlier one was still being applied, merged into one. A refresh can
/// take longer than the watcher's pace (a slow `git check-ignore` while a program keeps writing); applied one by one,
/// the events would queue up and the tree would fall further behind with each of them (TREEFILES A).
@MainActor
final class FileEventBacklog {
    /// One element while something is pending; ends after `finish()`.
    let arrivals: AsyncStream<Void>
    private let arrival: AsyncStream<Void>.Continuation
    private var pending: FileChangeEvent?

    init() {
        (arrivals, arrival) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    }

    func add(_ event: FileChangeEvent) {
        pending = pending?.merged(with: event) ?? event
        arrival.yield()
    }

    /// Everything that arrived since the last call; `nil` when nothing did.
    func take() -> FileChangeEvent? {
        defer { pending = nil }
        return pending
    }

    /// No more events come; what is pending is still delivered.
    func finish() {
        arrival.finish()
    }
}
