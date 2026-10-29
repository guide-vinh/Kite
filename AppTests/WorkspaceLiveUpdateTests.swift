import CoreKit
import Foundation
@testable import Kite
import Testing

/// Drives the REAL watcher, lister, git status and ignore checker through the view models in a temp git repository.
@MainActor
@Suite(.serialized)
struct WorkspaceLiveUpdateTests {
    /// Acceptance budget: a change must show in both the tree and the git panel within this time.
    private static let budget: Duration = .seconds(1)
    /// How long a measurement keeps polling before it gives up (beyond the budget, to report the real value).
    private static let measureTimeout: Duration = .seconds(5)
    /// Deadline for the workspace's initial load (root listing, environment, first git status).
    private static let startTimeout: Duration = .seconds(10)
    private static let runs = 3

    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func startedWorkspace(_ repository: TemporaryGitRepository) async -> (LiveWorkspace, Task<Void, Never>) {
        let live = LiveWorkspace(repository: repository, loggerFactory: loggerFactory)
        let task = Task { await live.workspace.start() }
        let ready = await Poll.until(timeout: Self.startTimeout) {
            live.workspace.tree.isRootLoaded && live.hasStatus && live.workspace.tree.isGitignoreAvailable
        }
        #expect(ready, "workspace did not finish loading")
        await live.workspace.git.waitUntilIdle()
        return (live, task)
    }

    @Test func createRenameDeleteShowInTreeAndGitWithinOneSecond() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("tracked.txt")
        try await repository.run(["add", "tracked.txt"])
        try await repository.run(["commit", "--quiet", "-m", "initial"])
        let (live, task) = await startedWorkspace(repository)
        defer { task.cancel() }
        #expect(live.rootNames == ["tracked.txt"])

        var measurements: [LatencyMeasurement] = []
        for run in 1 ... Self.runs {
            measurements += try await measureRun(run, live: live, repository: repository)
        }
        for measurement in measurements {
            print(measurement.line)
            let both = try #require(measurement.both, "\(measurement.line)")
            #expect(both <= Self.budget, "\(measurement.line)")
        }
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

    @Test func ignoredDirectoryIsHiddenWhileTheToggleIsOn() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write(".gitignore", "build/\n*.log\n")
        try repository.write("build/output.o")
        try repository.write("debug.log")
        try repository.write("src/main.swift")
        let (live, task) = await startedWorkspace(repository)
        defer { task.cancel() }
        #expect(live.workspace.tree.respectGitignore)
        #expect(await Poll.until { live.rootNames == ["src"] }, "visible: \(live.rootNames)")
        #expect(!live.untrackedPaths.contains { $0.hasPrefix("build/") })

        await live.workspace.tree.setRespectGitignore(false)
        #expect(live.rootNames == ["build", "src", "debug.log"])
        await live.workspace.tree.setRespectGitignore(true)
        #expect(live.rootNames == ["src"])
        #expect(live.workspace.errorMessage == nil)
    }
}
