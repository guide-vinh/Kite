import CoreKit
import Foundation
@testable import Kite
import Testing

/// The stories of brief 29B on the REAL git services in a temp repository with an isolated config, driven through the
/// workspace's popup as the keys drive it.
@MainActor
@Suite(.serialized)
struct BranchStoryTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// `main` (a.txt = "main", shared.txt) and `other` (a.txt = "other"), on `main`.
    private func twoBranches(_ repository: TemporaryGitRepository) async throws {
        try await repository.run(["switch", "--quiet", "--create", "main"])
        try repository.write("a.txt", "main\n")
        try repository.write("shared.txt", "same\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "main files"])
        try await repository.run(["switch", "--quiet", "--create", "other"])
        try repository.write("a.txt", "other\n")
        try await repository.run(["commit", "--quiet", "-am", "other files"])
        try await repository.run(["switch", "--quiet", "main"])
    }

    private func started(_ repository: TemporaryGitRepository) async
        -> (live: LiveWorkspace, popup: BranchPopupViewModel)
    {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.git.waitUntilIdle()
        return (live, live.workspace.branchPopup)
    }

    private func open(_ popup: BranchPopupViewModel) async {
        popup.present()
        await popup.loadTask?.value
    }

    private func selectRow(_ title: String, in popup: BranchPopupViewModel) {
        let index = popup.content.rows.firstIndex { $0.title == title } ?? 0
        popup.moveSelection(by: index - popup.selectedIndex)
    }

    private func settle(_ live: LiveWorkspace) async {
        await live.workspace.branchPopup.waitUntilOperationEnds()
        await live.workspace.git.waitUntilIdle()
    }

    private func head(_ repository: TemporaryGitRepository) async throws -> String {
        try await repository.output(["symbolic-ref", "--short", "HEAD"]).trimmingCharacters(in: .newlines)
    }

    private func read(_ path: String, _ repository: TemporaryGitRepository) throws -> String {
        try String(contentsOf: repository.url(path), encoding: .utf8)
    }

    @Test func switchChangesTheBranchAndTheButton() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        let (live, popup) = await started(repository)
        await open(popup)
        #expect(popup.content.rows.first { $0.isCurrent }?.title == "main")
        selectRow("other", in: popup)
        popup.confirm()
        await settle(live)
        #expect(try await head(repository) == "other")
        #expect(!popup.isPresented)
        #expect(live.workspace.branchLine?.title == "other")
    }

    @Test func createMakesTheBranchAndSwitches() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        let (live, popup) = await started(repository)
        await open(popup)
        popup.query = "feature/new"
        #expect(popup.confirmAlternate())
        await settle(live)
        #expect(try await head(repository) == "feature/new")
        #expect(live.workspace.branchLine?.title == "feature/new")
    }

    @Test func refusedThenCancelChangesNothing() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        try repository.write("a.txt", "local edit\n")
        let (live, popup) = await started(repository)
        let status = try await repository.output(["status", "--porcelain=v2"])
        await open(popup)
        selectRow("other", in: popup)
        popup.confirm()
        await settle(live)
        #expect(popup.flow.phase == .refused(
            BranchSwitchTarget(name: "other", action: .existing), files: ["a.txt"]
        ))
        popup.requestStash()
        popup.dismiss() // Back from the confirmation…
        popup.dismiss() // …and Cancel.
        #expect(!popup.isPresented)
        #expect(try await repository.output(["status", "--porcelain=v2"]) == status)
        #expect(try await repository.output(["stash", "list"]).isEmpty)
        #expect(try await head(repository) == "main")
        #expect(try read("a.txt", repository) == "local edit\n")
    }

    @Test func refusedThenStashAndSwitchKeepsTheChangesInTheStash() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        try repository.write("a.txt", "local edit\n")
        try repository.write("untracked.txt", "new\n")
        let (live, popup) = await started(repository)
        await open(popup)
        selectRow("other", in: popup)
        popup.confirm()
        await settle(live)
        popup.requestStash()
        #expect(try await repository.output(["stash", "list"]).isEmpty, "nothing before the confirmation")
        popup.confirm()
        await settle(live)
        #expect(try await head(repository) == "other")
        #expect(try read("a.txt", repository) == "other\n")
        #expect(!FileManager.default.fileExists(atPath: repository.url("untracked.txt").path))
        #expect(try await repository.output(["stash", "list", "--format=%s"]) == "On main: kite: switch to other\n")
        #expect(!popup.isPresented)
    }

    @Test func aLockedIndexShowsGitsOutputAndRetrySucceeds() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        let (live, popup) = await started(repository)
        await open(popup)
        selectRow("other", in: popup)
        let lock = repository.url(".git/index.lock")
        try Data().write(to: lock)
        popup.confirm()
        await settle(live)
        guard case let .failed(_, _, output) = popup.flow.phase else {
            Issue.record("expected failed, got \(popup.flow.phase)")
            return
        }
        #expect(output?.contains("index.lock") == true)
        try FileManager.default.removeItem(at: lock)
        popup.retry()
        await settle(live)
        #expect(try await head(repository) == "other")
    }

    @Test func notARepositoryHasNoPopup() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try FileManager.default.removeItem(at: repository.url(".git"))
        let (live, popup) = await started(repository)
        #expect(live.workspace.branchLine?.isInteractive == false)
        #expect(!popup.isAvailable)
        live.workspace.toggleBranches()
        #expect(!popup.isPresented)
    }

    @Test func aDetachedHeadListsTheCommitAndSwitchesBack() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        try await repository.run(["switch", "--quiet", "--detach", "other"])
        let (live, popup) = await started(repository)
        await open(popup)
        let first = try #require(popup.content.rows.first)
        #expect(first.kind == .head)
        #expect(first.isCurrent)
        #expect(first.title == live.workspace.branchLine?.title)
        selectRow("main", in: popup)
        popup.confirm()
        await settle(live)
        #expect(try await head(repository) == "main")
    }

    @Test func noCommitsYetListsTheBranchAndCreateWorks() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        let (live, popup) = await started(repository)
        await open(popup)
        #expect(popup.content.rows.map(\.kind) == [.head])
        popup.query = "first-branch"
        popup.confirm()
        await settle(live)
        #expect(try await head(repository) == "first-branch")
    }

    @Test func aMergeInProgressBlocksSwitchAndCreate() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        try repository.write("a.txt", "main again\n")
        try await repository.run(["commit", "--quiet", "-am", "diverge"])
        try await repository.runAllowingFailure(["merge", "--quiet", "other"])
        let (live, popup) = await started(repository)
        #expect(live.workspace.branchLine?.operation != nil)
        await open(popup)
        selectRow("other", in: popup)
        popup.confirm()
        popup.query = "fresh"
        #expect(popup.content.createRow?.isEnabled == false)
        #expect(popup.confirmAlternate())
        await settle(live)
        #expect(try await head(repository) == "main")
        #expect(try await !repository.succeeds(["rev-parse", "--verify", "refs/heads/fresh"]))
        #expect(popup.isPresented)
    }

    @Test func aNameWithASpaceIsRefusedAndAUnicodeNameWorks() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await twoBranches(repository)
        let (live, popup) = await started(repository)
        await open(popup)
        popup.query = "my branch"
        #expect(popup.content.createRow?.problem == .invalid)
        #expect(popup.confirmAlternate())
        await settle(live)
        #expect(try await head(repository) == "main")
        popup.query = "tính-năng"
        #expect(popup.content.createRow?.isEnabled == true)
        #expect(popup.confirmAlternate())
        await settle(live)
        #expect(live.workspace.branchLine?.title == "tính-năng")
        await open(popup)
        #expect(popup.content.rows.first { $0.isCurrent }?.title == "tính-năng")
    }
}
