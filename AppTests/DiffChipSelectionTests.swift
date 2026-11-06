import CoreKit
import Foundation
@testable import Kite
import Testing

/// Which row the Changes list selects after a file moves (brief 29B r4 fix 1, F3), on the REAL git services in a temp
/// repository with an isolated config.
@MainActor
@Suite(.serialized)
struct DiffChipSelectionTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func base(_ repository: TemporaryGitRepository) async throws {
        try await repository.run(["switch", "--quiet", "--create", "main"])
        try repository.write("a.txt", "one\ntwo\nthree\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first"])
    }

    private func started(_ repository: TemporaryGitRepository) async -> LiveWorkspace {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.git.waitUntilIdle()
        _ = await Poll.until { live.workspace.editorTabs.diffService != nil }
        return live
    }

    private func refresh(_ live: LiveWorkspace) async {
        live.workspace.git.requestRefresh()
        await live.workspace.git.waitUntilIdle()
    }

    @discardableResult
    private func open(
        _ path: String, _ section: GitSectionKind, _ live: LiveWorkspace
    ) async throws -> DiffTabViewModel {
        let changes = live.workspace.changes
        let row = try #require(changes.presentation?.rows(in: section).first { $0.path == path })
        let root = try #require(changes.presentation?.repositoryRoot)
        await live.workspace.openDiff(of: row, repository: root, pinned: false).value
        let diff = try #require(live.workspace.editorTabs.activeTab?.diff)
        await diff.waitUntilIdle()
        return diff
    }

    private func withRepository(_ body: (TemporaryGitRepository) async throws -> Void) async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await body(repository)
    }

    @Test func theListSelectsTheFilesNewRowAfterTheChip() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "one\nchanged\nthree\n")
            try repository.write("b.txt", "other\n")
            try await repository.run(["add", "b.txt"])
            try await repository.run(["commit", "--quiet", "-m", "second"])
            try repository.write("b.txt", "changed\n")
            let live = await started(repository)
            let changes = live.workspace.changes
            let unstaged = GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt"))
            let staged = GitChangeRowID(section: .staged, path: GitRepositoryPath("a.txt"))
            changes.userSelected([unstaged])
            let diff = try await open("a.txt", .unstaged, live)
            diff.performChip()
            await changes.waitUntilIdle()
            await refresh(live)
            #expect(changes.selection == [staged])
            #expect(diff.key.side == .staged)
            diff.performChip()
            await changes.waitUntilIdle()
            await refresh(live)
            #expect(changes.selection == [unstaged])
        }
    }

    @Test func aRowButtonKeepsTheSuccessorRule() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("b.txt", "other\n")
            try await repository.run(["add", "b.txt"])
            try await repository.run(["commit", "--quiet", "-m", "second"])
            try repository.write("a.txt", "one\nchanged\nthree\n")
            try repository.write("b.txt", "changed\n")
            let live = await started(repository)
            let changes = live.workspace.changes
            changes.userSelected([GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt"))])
            try await open("a.txt", .unstaged, live)
            let row = try #require(changes.selectedRows.first)
            changes.perform(.stage, on: [row])
            await changes.waitUntilIdle()
            await refresh(live)
            #expect(changes.selection == [GitChangeRowID(section: .unstaged, path: GitRepositoryPath("b.txt"))])
        }
    }
}
