import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Brief 29B round 4's stories on the REAL git services in a temp repository with an isolated config.
@MainActor
@Suite(.serialized)
struct DiffStoryTests {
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

    /// Opens the row of `path` in `section` as a click would, and waits for its content.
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

    private func texts(_ diff: DiffTabViewModel, _ kind: DiffRow.Kind) -> [String] {
        diff.content.document?.unified.rows.filter { $0.kind == kind }.map(\.text) ?? []
    }

    private func withRepository(_ body: (TemporaryGitRepository) async throws -> Void) async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await body(repository)
    }

    @Test func stagedAndWorktreeDiffsShowTheirOwnSide() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "one\nstaged\nthree\n")
            try await repository.run(["add", "a.txt"])
            try repository.write("a.txt", "one\nworktree\nthree\n")
            let live = await started(repository)
            let staged = try await open("a.txt", .staged, live)
            #expect(texts(staged, .added) == ["staged"])
            #expect(texts(staged, .removed) == ["two"])
            let worktree = try await open("a.txt", .unstaged, live)
            #expect(texts(worktree, .added) == ["worktree"])
            #expect(texts(worktree, .removed) == ["staged"])
        }
    }

    @Test func stageFromTheDiffFollowsTheFileAndBack() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "one\nchanged\nthree\n")
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            diff.performChip()
            await live.workspace.changes.waitUntilIdle()
            await refresh(live)
            await diff.waitUntilIdle()
            #expect(diff.key.side == .staged)
            #expect(texts(diff, .added) == ["changed"])
            diff.performChip()
            await live.workspace.changes.waitUntilIdle()
            await refresh(live)
            await diff.waitUntilIdle()
            #expect(diff.key.side == .unstaged)
            try repository.write("a.txt", "one\ntwo\nthree\n")
            await refresh(live)
            await diff.waitUntilIdle()
            #expect(diff.content.body == .noChanges)
            #expect(live.workspace.editorTabs.activeTab?.diff === diff)
        }
    }

    @Test func stagingToASideWithATabLeavesOneTab() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "one\nstaged\nthree\n")
            try await repository.run(["add", "a.txt"])
            try repository.write("a.txt", "one\nworktree\nthree\n")
            let live = await started(repository)
            let tabs = live.workspace.editorTabs
            let staged = try await open("a.txt", .staged, live)
            try tabs.keepOpen(#require(tabs.activeTab?.id))
            let worktree = try await open("a.txt", .unstaged, live)
            worktree.performChip()
            await live.workspace.changes.waitUntilIdle()
            await refresh(live)
            _ = await Poll.until { tabs.tabs.count == 1 }
            #expect(tabs.tabs.count == 1)
            #expect(tabs.activeTab?.diff === staged)
            await staged.waitUntilIdle()
            #expect(texts(staged, .added) == ["worktree"])
        }
    }

    @Test func untrackedIsAllAdded() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("n.txt", "x\ny\n")
            let live = await started(repository)
            let diff = try await open("n.txt", .untracked, live)
            #expect(texts(diff, .added) == ["x", "y"])
            #expect(diff.content.notes == [.untracked])
        }
    }

    @Test func deletedIsAllRemoved() async throws {
        try await withRepository { repository in
            try await base(repository)
            try FileManager.default.removeItem(at: repository.url("a.txt"))
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            #expect(texts(diff, .removed) == ["one", "two", "three"])
            #expect(diff.content.notes == [.deleted])
            #expect(live.workspace.editorTabs.activeTab?.showsInfo == false)
        }
    }

    @Test func renameWithoutAndWithChanges() async throws {
        try await withRepository { repository in
            try await base(repository)
            try await repository.run(["mv", "a.txt", "b.txt"])
            let live = await started(repository)
            let pure = try await open("b.txt", .staged, live)
            #expect(pure.content.body == .renamedOnly)
            #expect(pure.content.renamedFrom == "a.txt")
            #expect(pure.content.notes == [.renamed(similarity: 100)])

            try repository.write("b.txt", "one\ntwo\nthree\nfour\n")
            try await repository.run(["add", "."])
            let again = await started(repository)
            let edited = try await open("b.txt", .staged, again)
            #expect(texts(edited, .added) == ["four"])
            #expect(edited.content.renamedFrom == "a.txt")
        }
    }

    @Test func modeChange() async throws {
        try await withRepository { repository in
            try await base(repository)
            try await repository.run(["config", "core.fileMode", "true"])
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: repository.url("a.txt").path
            )
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            #expect(diff.content.body == .modeChanged(.becameExecutable))
            #expect(diff.content.notes == [.mode(old: "100644", new: "100755")])
        }
    }

    @Test func binaryShowsItsSizes() async throws {
        try await withRepository { repository in
            try await base(repository)
            try Data([0, 1, 2, 0, 3]).write(to: repository.url("b.bin"))
            try await repository.run(["add", "."])
            try await repository.run(["commit", "--quiet", "-m", "bin"])
            try Data([0, 1, 2, 0, 3, 4, 5]).write(to: repository.url("b.bin"))
            let live = await started(repository)
            let diff = try await open("b.bin", .unstaged, live)
            #expect(diff.content.body == .binary(old: 5, new: 7))
        }
    }

    @Test func aLargeFileShowsTheLargeStateEvenForASmallPatch() async throws {
        try await withRepository { repository in
            try await base(repository)
            let line = String(repeating: "x", count: 99) + "\n"
            let text = String(repeating: line, count: Int(Limits.maxEditableFileSize) / 100 + 10)
            try repository.write("big.txt", text)
            try await repository.run(["add", "."])
            try await repository.run(["commit", "--quiet", "-m", "big"])
            try repository.write("big.txt", "changed\n" + text)
            let live = await started(repository)
            let diff = try await open("big.txt", .unstaged, live)
            #expect(diff.content.body == .large(exceedsFileLimit: true))
            // "Open read-only" opens the normal editor tab beside the diff.
            await live.workspace.openPermanently(repository.url("big.txt")).value
            let tabs = live.workspace.editorTabs
            #expect(tabs.tabs.count == 2)
            #expect(tabs.activeEditor?.document?.isReadOnly == true)
        }
    }

    /// UX2-42: markers, ours and theirs in their own rows; Mark resolved names the markers left (review B-m7).
    @Test func aConflictShowsItsMarkersOursAndTheirs() async throws {
        try await withRepository { repository in
            try await base(repository)
            try await repository.run(["switch", "--quiet", "--create", "other"])
            try repository.write("a.txt", "one\nother\nthree\n")
            try await repository.run(["commit", "--quiet", "-am", "other"])
            try await repository.run(["switch", "--quiet", "main"])
            try repository.write("a.txt", "one\nmain\nthree\n")
            try await repository.run(["commit", "--quiet", "-am", "main"])
            try await repository.runAllowingFailure(["merge", "--quiet", "other"])
            let live = await started(repository)
            let diff = try await open("a.txt", .conflicted, live)
            #expect(diff.content.notes == [.conflict])
            let markers = texts(diff, .conflictMarker)
            #expect(markers.count == 3)
            #expect(markers.first?.hasPrefix("<<<<<<<") == true)
            #expect(markers.last?.hasPrefix(">>>>>>>") == true)
            #expect(texts(diff, .conflictOurs) == ["main"])
            #expect(texts(diff, .conflictTheirs) == ["other"])
            #expect(texts(diff, .added).isEmpty)
            #expect(texts(diff, .context) == ["one", "three"])
            #expect(diff.chip == .markResolved)
            #expect(diff.conflictsBeforeMarking == 1, "the chip names what remains; the click asks first")
        }
    }

    @Test func anOutsideEditRefreshes() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "one\nfirst\nthree\n")
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            try repository.write("a.txt", "one\nsecond\nthree\n")
            await live.workspace.handle(FileChangeEvent(
                directories: [repository.root], gitMetadataChanged: false, requiresRescan: false
            ))
            await live.workspace.git.waitUntilIdle()
            await diff.waitUntilIdle()
            #expect(texts(diff, .added) == ["second"])
        }
    }

    @Test func aRepositoryThatGoesAwayShowsTheError() async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write("a.txt", "x\n")
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            try FileManager.default.removeItem(at: repository.url(".git"))
            await diff.reload()
            if case .failed = diff.content.body {} else {
                Issue.record("expected the failed state, got \(diff.content.body)")
            }
        }
    }

    @Test func noCommitsYetShowsTheStagedFile() async throws {
        try await withRepository { repository in
            try repository.write("first.txt", "hello\n")
            try await repository.run(["add", "."])
            let live = await started(repository)
            let diff = try await open("first.txt", .staged, live)
            #expect(texts(diff, .added) == ["hello"])
        }
    }

    @Test func detachedHeadWorks() async throws {
        try await withRepository { repository in
            try await base(repository)
            try await repository.run(["switch", "--quiet", "--detach"])
            try repository.write("a.txt", "detached\n")
            let live = await started(repository)
            let diff = try await open("a.txt", .unstaged, live)
            #expect(texts(diff, .added) == ["detached"])
        }
    }

    @Test(arguments: ["with space.txt", "tệp có dấu.txt", "new\nline.txt"])
    func awkwardNames(name: String) async throws {
        try await withRepository { repository in
            try await base(repository)
            try repository.write(name, "content\n")
            try await repository.run(["add", "."])
            try await repository.run(["commit", "--quiet", "-m", "name"])
            try repository.write(name, "changed\n")
            let live = await started(repository)
            let diff = try await open(name, .unstaged, live)
            #expect(texts(diff, .added) == ["changed"])
        }
    }
}
