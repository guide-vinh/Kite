import Foundation

/// Probes the open projects' terminal sessions on a fixed interval for the rail's terminal and Claude badges.
///
/// One loop at a time (no overlapping probes: each round awaits every project before it sleeps). It starts only when
/// asked (`start()`, from the first rail that appears, so never before the first project window) and ends by itself
/// when no project is open; `stop()` ends it at once.
@MainActor
final class ProjectRailActivityPoller {
    typealias Sleep = @Sendable (Duration) async throws -> Void

    private let source: any ProjectRailSource
    private let interval: Duration
    private let sleep: Sleep
    private let onUpdate: @MainActor ([URL: ProjectRailTerminalActivity]) -> Void
    private var task: Task<Void, Never>?
    /// How many probe rounds ran (tests).
    private(set) var roundCount = 0

    init(
        source: any ProjectRailSource,
        interval: Duration,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) },
        onUpdate: @escaping @MainActor ([URL: ProjectRailTerminalActivity]) -> Void
    ) {
        self.source = source
        self.interval = interval
        self.sleep = sleep
        self.onUpdate = onUpdate
    }

    /// Whether the loop runs.
    var isRunning: Bool {
        task != nil
    }

    /// Starts the loop unless it runs already or no project is open.
    func start() {
        guard task == nil, !source.openProjectURLs.isEmpty else {
            return
        }
        task = Task { [weak self] in
            await self?.run()
        }
    }

    /// Ends the loop (its current probe round finishes without reporting).
    func stop() {
        task?.cancel()
        task = nil
    }

    private func run() async {
        while !Task.isCancelled {
            let urls = source.openProjectURLs
            guard !urls.isEmpty else {
                break
            }
            var statuses: [URL: ProjectRailTerminalActivity] = [:]
            for url in urls {
                statuses[url] = await ProjectRailTerminalActivity(activities: source.terminalActivities(for: url))
            }
            guard !Task.isCancelled else {
                return
            }
            roundCount += 1
            onUpdate(statuses)
            do {
                try await sleep(interval)
            } catch {
                return // Cancelled by `stop()`.
            }
        }
        if !Task.isCancelled {
            task = nil // No project is open: the loop ended by itself (`stop()` already cleared a cancelled one).
        }
    }
}
