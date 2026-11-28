import CoreKit
import Foundation
@testable import Kite
import Testing

/// The stories of brief 29B round 2 on the REAL git services in a temp repository with an isolated config, driven
/// through the workspace's Changes panel. The Trash is the fake of `LiveWorkspace`.
@MainActor
@Suite(.serialized)
struct GitChangesStoryTests {
    let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// `a.txt` and `b.txt` committed on `main`.
    func committed(_ repository: TemporaryGitRepository) async throws {
        try await repository.run(["switch", "--quiet", "--create", "main"])
        try repository.write("a.txt", "one\ntwo\n")
        try repository.write("b.txt", "b\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first"])
    }

    /// `c.txt` conflicts: `main` and `other` changed it differently; `s.txt` merged in cleanly and is staged.
    func merging(_ repository: TemporaryGitRepository) async throws {
        try await committed(repository)
        try repository.write("c.txt", "base\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "base"])
        try await repository.run(["switch", "--quiet", "--create", "other"])
        try repository.write("c.txt", "other\n")
        try repository.write("s.txt", "clean\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "other"])
        try await repository.run(["switch", "--quiet", "main"])
        try repository.write("c.txt", "main\n")
        try await repository.run(["commit", "--quiet", "-am", "main"])
        try await repository.runAllowingFailure(["merge", "--quiet", "other"])
    }

    func started(_ repository: TemporaryGitRepository) async -> LiveWorkspace {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.git.waitUntilIdle()
        return live
    }

    func refresh(_ live: LiveWorkspace) async {
        live.workspace.git.requestRefresh()
        await live.workspace.git.waitUntilIdle()
    }

    func rows(_ section: GitSectionKind, _ live: LiveWorkspace) -> [String] {
        live.workspace.changes.presentation?.rows(in: section).map(\.path) ?? []
    }

    func select(_ path: String, _ section: GitSectionKind, _ live: LiveWorkspace) {
        live.workspace.changes.userSelected([GitChangeRowID(section: section, path: GitRepositoryPath(path))])
    }

    func read(_ path: String, _ repository: TemporaryGitRepository) throws -> String {
        try String(contentsOf: repository.url(path), encoding: .utf8)
    }

    func porcelain(_ repository: TemporaryGitRepository) async throws -> String {
        try await repository.output(["status", "--porcelain=v2", "-z", "--branch", "--untracked-files=all"])
    }

    // MARK: Stage and unstage

    @Test func stageAndUnstageOneFile() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("a.txt", "changed\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("a.txt", .unstaged, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(rows(.staged, live) == ["a.txt"])
        #expect(rows(.unstaged, live).isEmpty)
        select("a.txt", .staged, live)
        model.toggleSelection()
        await model.waitUntilIdle()
        #expect(rows(.unstaged, live) == ["a.txt"])
        #expect(rows(.staged, live).isEmpty)
    }

    @Test func stageAllAndUnstageAll() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("a.txt", "changed\n")
        try repository.write("new.txt")
        try FileManager.default.removeItem(at: repository.url("b.txt"))
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        model.stageAll()
        await model.waitUntilIdle()
        #expect(Set(rows(.staged, live)) == ["a.txt", "b.txt", "new.txt"])
        model.unstageAll()
        await model.waitUntilIdle()
        #expect(rows(.staged, live).isEmpty)
        #expect(Set(rows(.unstaged, live)) == ["a.txt", "b.txt"])
        #expect(rows(.untracked, live) == ["new.txt"])
    }

    @Test func aSectionLinkLeavesUntrackedAlone() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("a.txt", "changed\n")
        try repository.write("new.txt")
        let live = await started(repository)
        defer { live.files.remove() }
        live.workspace.changes.performSectionLink(of: .unstaged)
        await live.workspace.changes.waitUntilIdle()
        #expect(rows(.staged, live) == ["a.txt"])
        #expect(rows(.untracked, live) == ["new.txt"])
    }

    @Test func unstagingARenameRestoresBothSides() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try await repository.run(["mv", "a.txt", "renamed.txt"])
        let live = await started(repository)
        defer { live.files.remove() }
        #expect(rows(.staged, live) == ["renamed.txt"])
        select("renamed.txt", .staged, live)
        live.workspace.changes.toggleSelection()
        await live.workspace.changes.waitUntilIdle()
        #expect(rows(.staged, live).isEmpty)
        #expect(rows(.unstaged, live) == ["a.txt"], "the old file reads as deleted again")
        #expect(rows(.untracked, live) == ["renamed.txt"])
    }

    // MARK: Discard

    @Test func discardRestoresTheWorktreeAndKeepsWhatIsStaged() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("a.txt", "staged\n")
        try await repository.run(["add", "a.txt"])
        try repository.write("a.txt", "staged\nworktree\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("a.txt", .unstaged, live)
        model.requestDiscardOfSelection()
        await model.waitUntilCountsLoad()
        let message = model.discardCard(locale: Locale(identifier: "en"))?.message
        #expect(message?.hasPrefix("1 added and 0 removed lines in a.txt") == true)
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(try read("a.txt", repository) == "staged\n")
        #expect(rows(.staged, live) == ["a.txt"])
        #expect(rows(.unstaged, live).isEmpty)
    }

    @Test func aBinaryFileShowsTheCardWithoutCounts() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try Data([0, 1, 2]).write(to: repository.url("x.bin"))
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "binary"])
        try Data([0, 3, 4]).write(to: repository.url("x.bin"))
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("x.bin", .unstaged, live)
        model.requestDiscardOfSelection()
        await model.waitUntilCountsLoad()
        let english = Locale(identifier: "en")
        #expect(model.discardCard(locale: english)?.message == GitChangesText.discardMessageNoCounts("x.bin"))
    }

    @Test func anUntrackedFileGoesToTheFakeTrashNotToNothing() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("dir/new.txt", "keep me\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("dir/new.txt", .untracked, live)
        model.requestDiscardOfSelection()
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(!FileManager.default.fileExists(atPath: repository.url("dir/new.txt").path(percentEncoded: false)))
        #expect(await live.files.contents() == ["new.txt"])
        #expect(rows(.untracked, live).isEmpty)
    }

    @Test func theStrictGateKeepsAFileAddedInTheMeantime() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("new.txt")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        select("new.txt", .untracked, live)
        model.requestDiscardOfSelection()
        try await repository.run(["add", "new.txt"]) // In the terminal, while the card is up.
        model.confirmDiscard()
        await model.waitUntilIdle()
        #expect(FileManager.default.fileExists(atPath: repository.url("new.txt").path(percentEncoded: false)))
        #expect(await live.files.contents().isEmpty)
        #expect(live.workspace.errorMessage == GitChangesText.trashSkipped(1))
    }

    /// Cancel, esc and ↩ on each kind of card: `status` and the bytes of every file stay the same.
    @Test func noAnswerButTheButtonChangesTheRepository() async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await committed(repository)
        try repository.write("a.txt", "changed\n")
        try repository.write("b.txt", "changed too\n")
        try repository.write("new.txt", "new\n")
        let live = await started(repository)
        defer { live.files.remove() }
        let model = live.workspace.changes
        let before = try await porcelain(repository)
        let selections: [Set<GitChangeRowID>] = [
            [GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt"))],
            [GitChangeRowID(section: .untracked, path: GitRepositoryPath("new.txt"))],
            [
                GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt")),
                GitChangeRowID(section: .unstaged, path: GitRepositoryPath("b.txt")),
            ],
            [
                GitChangeRowID(section: .unstaged, path: GitRepositoryPath("a.txt")),
                GitChangeRowID(section: .untracked, path: GitRepositoryPath("new.txt")),
            ],
        ]
        for selection in selections {
            for answer in [model.cancelDiscard, model.dismiss, model.confirm] {
                model.userSelected(selection)
                model.requestDiscardOfSelection()
                await model.waitUntilCountsLoad()
                #expect(model.discardRequest != nil)
                answer()
                await model.waitUntilIdle()
            }
        }
        #expect(try await porcelain(repository) == before)
        #expect(try read("a.txt", repository) == "changed\n")
        #expect(try read("b.txt", repository) == "changed too\n")
        #expect(try read("new.txt", repository) == "new\n")
        #expect(await live.files.contents().isEmpty)
    }
}
