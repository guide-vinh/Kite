import CoreKit
import Foundation
@testable import Kite
import Testing

/// Opt-in performance check (`make perf-fs`, `KITE_PERF_TESTS=1`; not part of `make test`): the REAL FSEvents
/// watcher, lister, git status and ignore checker in a temp git repository. A create, a rename and a delete, 3 runs
/// each, must each show in both the tree and the git panel within `LatencyMeasurement.budget` (1 s, CLAUDE.md §7).
/// Prints every measurement and min / median / max. It measures wall-clock time, so it is not run on a loaded
/// machine by `make test`; `WorkspaceLiveUpdateTests` checks the same behaviour deterministically.
@MainActor
@Suite(.serialized)
struct WorkspaceLiveUpdatePerformanceTests {
    nonisolated static let enableVariable = "KITE_PERF_TESTS"
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment[enableVariable] != nil
    /// How long a measurement keeps polling before it gives up (beyond the budget, to report the real value).
    private static let measureTimeout: Duration = .seconds(5)
    /// Deadline for the workspace's initial load (root listing, environment, first git status).
    private static let startTimeout: Duration = .seconds(10)
    private static let runs = 3

    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func createRenameDeleteShowInTreeAndGitWithinOneSecond() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("tracked.txt")
        try await repository.run(["add", "tracked.txt"])
        try await repository.run(["commit", "--quiet", "-m", "initial"])
        let live = LiveWorkspace(repository: repository, loggerFactory: loggerFactory)
        let task = Task { await live.workspace.start() }
        defer { task.cancel() }
        let ready = await Poll.until(timeout: Self.startTimeout) {
            live.workspace.tree.isRootLoaded && live.hasStatus && live.workspace.tree.isGitignoreAvailable
        }
        try #require(ready, "workspace did not finish loading")
        await live.workspace.git.waitUntilIdle()
        #expect(live.rootNames == ["tracked.txt"])

        var measurements: [LatencyMeasurement] = []
        for run in 1 ... Self.runs {
            measurements += try await measureRun(run, live: live, repository: repository)
        }
        for measurement in measurements {
            print(measurement.line)
            let both = try #require(measurement.both, "\(measurement.line)")
            #expect(both <= LatencyMeasurement.budget, "\(measurement.line)")
        }
        print(LatencyMeasurement.summary(of: measurements))
        #expect(live.workspace.errorMessage == nil)
    }

    private func measureRun(
        _ run: Int,
        live: LiveWorkspace,
        repository: TemporaryGitRepository
    ) async throws -> [LatencyMeasurement] {
        let created = "new-\(run).txt"
        let renamed = "renamed-\(run).txt"
        let create = try await LatencyMeasurement.measure(
            operation: "create", run: run, timeout: Self.measureTimeout,
            action: { try repository.write(created) },
            tree: { live.rootNames.contains(created) },
            git: { live.untrackedPaths.contains(created) }
        )
        let rename = try await LatencyMeasurement.measure(
            operation: "rename", run: run, timeout: Self.measureTimeout,
            action: { try FileManager.default.moveItem(at: repository.url(created), to: repository.url(renamed)) },
            tree: { live.rootNames.contains(renamed) && !live.rootNames.contains(created) },
            git: { live.untrackedPaths.contains(renamed) && !live.untrackedPaths.contains(created) }
        )
        let delete = try await LatencyMeasurement.measure(
            operation: "delete", run: run, timeout: Self.measureTimeout,
            action: { try FileManager.default.removeItem(at: repository.url(renamed)) },
            tree: { !live.rootNames.contains(renamed) },
            git: { !live.untrackedPaths.contains(renamed) && live.hasStatus }
        )
        return [create, rename, delete]
    }
}
