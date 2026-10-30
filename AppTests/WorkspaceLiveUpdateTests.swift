import CoreKit
import Foundation
@testable import Kite
import Testing

/// Drives the REAL lister, git status and ignore checker through the view models in a temp git repository. The
/// watcher is a fake whose stream ends at once, so `start()` returns when the workspace has loaded and each test
/// applies the file system event itself (`handle(_:)`, what the watcher stream feeds) and awaits its effects: no
/// test waits on a deadline or measures time. The real FSEvents latency budget is measured by
/// `WorkspaceLiveUpdatePerformanceTests` (`make perf-fs`).
@MainActor
@Suite(.serialized)
struct WorkspaceLiveUpdateTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// The workspace after its initial load: root listed, environment resolved, first git status shown and the
    /// repository context handed to the tree.
    private func startedWorkspace(_ repository: TemporaryGitRepository) async -> LiveWorkspace {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.git.waitUntilIdle()
        #expect(live.workspace.tree.isRootLoaded)
        #expect(live.hasStatus)
        #expect(live.workspace.tree.isGitignoreAvailable)
        return live
    }

    /// The event the watcher reports for a change directly in the root folder, applied as the stream would.
    private func applyRootEvent(_ live: LiveWorkspace, _ repository: TemporaryGitRepository) async {
        await live.workspace.handle(
            FileChangeEvent(directories: [repository.root], gitMetadataChanged: false, requiresRescan: false)
        )
        await live.workspace.git.waitUntilIdle()
    }

    @Test func createRenameDeleteShowInTreeAndGit() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("tracked.txt")
        try await repository.run(["add", "tracked.txt"])
        try await repository.run(["commit", "--quiet", "-m", "initial"])
        let live = await startedWorkspace(repository)
        #expect(live.rootNames == ["tracked.txt"])
        #expect(live.untrackedPaths.isEmpty)

        try repository.write("new.txt")
        await applyRootEvent(live, repository)
        #expect(live.rootNames == ["tracked.txt", "new.txt"])
        #expect(live.untrackedPaths == ["new.txt"])

        try FileManager.default.moveItem(at: repository.url("new.txt"), to: repository.url("renamed.txt"))
        await applyRootEvent(live, repository)
        #expect(live.rootNames == ["tracked.txt", "renamed.txt"])
        #expect(live.untrackedPaths == ["renamed.txt"])

        try FileManager.default.removeItem(at: repository.url("renamed.txt"))
        await applyRootEvent(live, repository)
        #expect(live.rootNames == ["tracked.txt"])
        #expect(live.untrackedPaths.isEmpty)
        #expect(live.hasStatus)
        #expect(live.workspace.errorMessage == nil)
    }

    @Test func ignoredDirectoryIsHiddenWhileTheToggleIsOn() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write(".gitignore", "build/\n*.log\n")
        try repository.write("build/output.o")
        try repository.write("debug.log")
        try repository.write("src/main.swift")
        let live = await startedWorkspace(repository)
        #expect(live.workspace.tree.respectGitignore)
        #expect(live.rootNames == ["src"], "visible: \(live.rootNames)")
        #expect(!live.untrackedPaths.contains { $0.hasPrefix("build/") })

        await live.workspace.tree.setRespectGitignore(false)
        #expect(live.rootNames == ["build", "src", "debug.log"])
        await live.workspace.tree.setRespectGitignore(true)
        #expect(live.rootNames == ["src"])
        #expect(live.workspace.errorMessage == nil)
    }
}
