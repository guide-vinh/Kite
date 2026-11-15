import CoreKit
import Foundation
@testable import Kite
import Testing

/// The stories of brief 29B round 2 in each repository state, and with awkward file names.
extension GitChangesStoryTests {
    // MARK: Repository states

    @Test func notARepositoryOffersNothing() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try FileManager.default.removeItem(at: repository.url(".git"))
        try repository.write("a.txt")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        #expect(live.workspace.git.state == .notARepository)
        #expect(!model.canStageAll)
        model.stageAll()
        model.requestDiscardOfSelection()
        await model.waitUntilIdle()
        #expect(model.discard.phase == .idle)
        #expect(live.workspace.errorMessage == nil)
    }

    @Test func stageAndUnstageOnAnUnbornBranch() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try repository.write("first.txt")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("first.txt", .untracked, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(rows(.staged, live) == ["first.txt"])
        model.unstageAll()
        await model.waitUntilIdle()
        #expect(rows(.untracked, live) == ["first.txt"])
        #expect(live.workspace.errorMessage == nil)
    }

    @Test func stageAllDuringAMergeLeavesTheConflict() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await merging(repository)
        try repository.write("a.txt", "changed\n")
        try repository.write("new.txt")
        let live = await started(repository)
        defer { live.files.remove() }
        #expect(rows(.conflicted, live) == ["c.txt"])
        live.workspace.changes.stageAll()
        await live.workspace.changes.waitUntilIdle()
        #expect(rows(.conflicted, live) == ["c.txt"], "git add -A would have marked it resolved")
        #expect(Set(rows(.staged, live)) == ["a.txt", "new.txt", "s.txt"])
        #expect(try await repository.output(["ls-files", "--unmerged"]).isEmpty == false)
    }

    @Test func unstageAllDuringAMergeKeepsTheMergeAndTheConflict() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await merging(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        #expect(rows(.staged, live) == ["s.txt"])
        let markers = try read("c.txt", repository)
        model.unstageAll()
        await model.waitUntilIdle()
        #expect(rows(.staged, live).isEmpty)
        #expect(rows(.conflicted, live) == ["c.txt"])
        #expect(try await repository.succeeds(["rev-parse", "--verify", "--quiet", "MERGE_HEAD"]), "the merge is on")
        #expect(try read("c.txt", repository) == markers)
        #expect(live.workspace.errorMessage == nil)
    }

    @Test func markResolvedStagesTheFileOnAnExplicitClick() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await merging(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("c.txt", .conflicted, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(rows(.conflicted, live) == ["c.txt"], "Space never resolves")
        model.perform(.markResolved, on: model.selectedRows)
        await model.waitUntilIdle()
        #expect(rows(.conflicted, live) == ["c.txt"], "the markers are still in the file: it asks first (review B-m7)")
        let question = try #require(model.markResolvedQuestion)
        #expect(question.remaining == 1)
        model.confirmMarkResolved(question)
        await model.waitUntilIdle()
        #expect(rows(.conflicted, live).isEmpty)
        #expect(rows(.staged, live).contains("c.txt"))
    }

    @Test func aDetachedHeadStagesAndUnstages() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try await repository.run(["switch", "--quiet", "--detach"])
        try repository.write("a.txt", "changed\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        model.stageAll()
        await model.waitUntilIdle()
        #expect(rows(.staged, live) == ["a.txt"])
        model.unstageAll()
        await model.waitUntilIdle()
        #expect(rows(.unstaged, live) == ["a.txt"])
    }

    @Test(arguments: ["with space.txt", "tiếng việt.txt", "line\nbreak.txt"])
    func namesReachGitAndTheTrashExactly(name: String) async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write(name, "one\n")
        try await repository.run(["add", "--", name])
        try await repository.run(["commit", "--quiet", "-m", "named"])
        try repository.write(name, "two\n")
        let trashed = "new \(name)"
        try repository.write(trashed, "gone\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select(name, .unstaged, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(rows(.staged, live) == [name])
        select(name, .staged, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        select(name, .unstaged, live)
        model.requestDiscardOfSelection()
        await model.waitUntilCountsLoad()
        model.confirmDiscard()
        select(trashed, .untracked, live)
        model.requestDiscardOfSelection()
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(try read(name, repository) == "one\n")
        #expect(await live.files.contents() == [trashed])
        #expect(live.workspace.errorMessage == nil)
    }
}
