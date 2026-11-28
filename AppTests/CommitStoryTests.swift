import CoreKit
import Foundation
@testable import Kite
import Testing

/// The stories of brief 29B round 3 on the REAL git services in a temp repository with an isolated config, driven
/// through the workspace's commit area.
@MainActor
@Suite(.serialized)
struct CommitStoryTests {
    let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func repository() async throws -> TemporaryGitRepository {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        try await repository.run(["switch", "--quiet", "--create", "main"])
        return repository
    }

    private func committed(_ repository: TemporaryGitRepository) async throws {
        try repository.write("a.txt", "one\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first\n\nthe body"])
    }

    /// `c.txt` conflicts between `main` and `other`.
    private func merge(_ repository: TemporaryGitRepository) async throws {
        try repository.write("c.txt", "base\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "base"])
        try await repository.run(["switch", "--quiet", "--create", "other"])
        try repository.write("c.txt", "other\n")
        try await repository.run(["commit", "--quiet", "-am", "other"])
        try await repository.run(["switch", "--quiet", "main"])
        try repository.write("c.txt", "main\n")
        try await repository.run(["commit", "--quiet", "-am", "main"])
        try await repository.runAllowingFailure(["merge", "--quiet", "other"])
    }

    private func started(_ repository: TemporaryGitRepository) async -> LiveWorkspace {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.commit.waitUntilIdle()
        return live
    }

    private func refresh(_ live: LiveWorkspace) async {
        live.workspace.git.requestRefresh()
        await live.workspace.commit.waitUntilIdle()
    }

    private func stage(_ repository: TemporaryGitRepository, _ path: String = "b.txt") async throws {
        try repository.write(path, "staged\n")
        try await repository.run(["add", "."])
    }

    private func head(_ repository: TemporaryGitRepository) async throws -> String {
        try await repository.output(["rev-parse", "HEAD"])
    }

    private func count(_ repository: TemporaryGitRepository) async throws -> String {
        try await repository.output(["rev-list", "--count", "HEAD"])
    }

    private func message(_ repository: TemporaryGitRepository) async throws -> String {
        try await repository.output(["log", "-1", "--format=%B"])
    }

    private func commit(_ live: LiveWorkspace, _ text: String) async {
        live.workspace.commit.draft = text
        live.workspace.commit.commit()
        await live.workspace.commit.waitUntilIdle()
    }

    @Test func commit() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        await commit(live, "Add b")
        let model = live.workspace.commit
        #expect(try await message(repository) == "Add b\n\n")
        #expect(try await count(repository) == "2\n")
        #expect(model.draft.isEmpty)
        let short = try await head(repository).prefix(Limits.shortObjectIDLength)
        #expect(model.success?.text(locale: Locale(identifier: "en")) == "Committed \(short) · Add b")
        #expect(live.workspace.changes.presentation?.isClean == true, "Staged empties")
    }

    @Test func hookFailureShowsItsBytesKeepsTheMessageAndCommitsNothing() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await stage(repository)
        let hook = repository.url(".git/hooks/commit-msg")
        try repository.write(
            ".git/hooks/commit-msg",
            "#!/bin/sh\nprintf '  subject: bad \\n\\ttabbed ü\\n\\n'\nexit 1\n"
        )
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hook.path)
        let live = await started(repository)
        defer { live.files.remove() }
        let before = try await head(repository)
        await commit(live, "Bad subject")
        let model = live.workspace.commit
        #expect(model.failure?.output == "  subject: bad \n\ttabbed ü\n\n")
        #expect(model.failure?.displayedOutput == "  subject: bad \n\ttabbed ü\n\n")
        #expect(model.failure?.message == nil)
        #expect(model.draft == "Bad subject")
        #expect(try await head(repository) == before)
        #expect(live.workspace.errorMessage == nil)
        #expect(live.workspace.changes.presentation?.rows(in: .staged).count == 1)
    }

    @Test func amendConfirmReplacesTheCommit() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.commit
        let before = try await head(repository)
        model.toggleAmend()
        await model.waitUntilIdle()
        model.confirmAmend()
        #expect(model.draft == "first\n\nthe body")
        model.draft = "reworded"
        model.commit()
        await model.waitUntilIdle()
        #expect(try await head(repository) != before)
        #expect(try await count(repository) == "1\n")
        #expect(try await message(repository) == "reworded\n\n")
        #expect(try await repository.output(["ls-tree", "--name-only", "HEAD"]) == "a.txt\nb.txt\n")
        #expect(!model.isAmending)
    }

    @Test func amendCancelLeavesHeadAlone() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.commit
        let before = try await head(repository)
        model.draft = "Mine"
        model.toggleAmend()
        await model.waitUntilIdle()
        #expect(model.amendCard != nil)
        model.cancelAmend()
        await refresh(live)
        #expect(try await head(repository) == before)
        #expect(model.draft == "Mine")
        #expect(!model.isAmending)
    }

    @Test func aPushedCommitThenANewOne() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await repository.run(["update-ref", "refs/remotes/origin/main", "HEAD"])
        try await repository.run(["config", "remote.origin.url", repository.root.path])
        try await repository.run(["config", "remote.origin.fetch", "+refs/heads/*:refs/remotes/origin/*"])
        try await repository.run(["config", "branch.main.remote", "origin"])
        try await repository.run(["config", "branch.main.merge", "refs/heads/main"])
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.commit
        #expect(model.amendAvailability == .pushed)
        await commit(live, "Add b")
        #expect(model.amendAvailability == .available(ahead: 1))
        model.toggleAmend()
        await model.waitUntilIdle()
        #expect(model.amendCard?.message(locale: Locale(identifier: "en")).contains("Add b") == true)
        #expect(model.amendCard?.message(locale: Locale(identifier: "en")).contains("1 commit ahead") == true)
        model.cancelAmend()
    }

    @Test func noCommitsYet() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        #expect(live.workspace.commit.amendAvailability == .unavailable)
        await commit(live, "First")
        #expect(try await count(repository) == "1\n")
        #expect(live.workspace.commit.failure == nil)
        #expect(live.workspace.commit.amendAvailability == .available(ahead: nil))
    }

    @Test func mergeBlocksOnTheConflictThenConcludes() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await merge(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.commit
        #expect(model.draft == "Merge branch 'other'")
        #expect(!model.canCommit)
        #expect(model.amendAvailability == .unavailable)
        let before = try await head(repository)
        model.commit()
        await model.waitUntilIdle()
        #expect(try await head(repository) == before)
        try repository.write("c.txt", "resolved\n")
        try await repository.run(["add", "c.txt"])
        await refresh(live)
        #expect(model.draft == "Merge branch 'other'")
        #expect(model.canCommit)
        model.commit()
        await model.waitUntilIdle()
        #expect(try await repository.output(["log", "-1", "--format=%P"]).split(separator: " ").count == 2)
        #expect(try await message(repository) == "Merge branch 'other'\n\n")
        #expect(model.draft.isEmpty)
        #expect(live.workspace.commit.presentation?.operation == GitOperation.none)
    }

    @Test func aCustomCommentCharacterStripsTheConflictsToo() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await repository.run(["config", "core.commentChar", ";"])
        try await committed(repository)
        try await merge(repository)
        let raw = try String(contentsOf: repository.url(".git/MERGE_MSG"), encoding: .utf8)
        #expect(raw.contains("; Conflicts:"))
        let live = await started(repository)
        defer { live.files.remove() }
        #expect(live.workspace.commit.draft == "Merge branch 'other'")
    }

    @Test func typedTextIsNotOverwrittenByAMerge() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        live.workspace.commit.draft = "Mine"
        try await merge(repository)
        await refresh(live)
        #expect(live.workspace.commit.presentation?.operation == .merging)
        #expect(live.workspace.commit.draft == "Mine")
    }

    @Test func aMissingIdentityShowsTheHintAndGitsOutput() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await repository.run(["config", "--unset", "user.name"])
        try await repository.run(["config", "--unset", "user.email"])
        try await repository.run(["config", "user.useConfigOnly", "true"])
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        await commit(live, "Keep me")
        let model = live.workspace.commit
        #expect(model.failure?.message == .identityHint)
        #expect(model.failure?.output?.isEmpty == false)
        #expect(model.draft == "Keep me")
        #expect(try await repository.succeeds(["rev-parse", "--verify", "--quiet", "HEAD"]) == false)
    }

    @Test func detachedHead() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await repository.run(["switch", "--quiet", "--detach"])
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.commit
        #expect(model.amendAvailability == .available(ahead: nil))
        await commit(live, "On detached")
        #expect(try await message(repository) == "On detached\n\n")
        model.toggleAmend()
        await model.waitUntilIdle()
        #expect(model.amendCard?.message(locale: Locale(identifier: "en")).contains("ahead") == false)
        model.cancelAmend()
    }

    @Test func aUnicodeMessageArrivesExactly() async throws {
        let repository = try await repository()
        defer { repository.remove() }
        try await committed(repository)
        try await stage(repository)
        let live = await started(repository)
        defer { live.files.remove() }
        await commit(live, "Sửa lỗi đếm từ 🪁\n\nThân: “trích dẫn”")
        #expect(try await message(repository) == "Sửa lỗi đếm từ 🪁\n\nThân: “trích dẫn”\n\n")
        let summary = live.workspace.commit.success?.text(locale: Locale(identifier: "en")) ?? ""
        #expect(summary.hasSuffix("· Sửa lỗi đếm từ 🪁"))
    }
}
