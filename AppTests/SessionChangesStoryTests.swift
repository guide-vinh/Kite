import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// G2's story on the REAL git services in a temp repository with an isolated config (FR-GIT-21, FR-GIT-23,
/// FR-GIT-24): edits from before the baseline are not listed, edits after it are, and a row opens its session diff.
@MainActor
@Suite(.serialized)
struct SessionChangesStoryTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func withRepository(_ body: (TemporaryGitRepository) async throws -> Void) async throws {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        defer { repository.remove() }
        try await body(repository)
    }

    private func started(_ repository: TemporaryGitRepository) async -> LiveWorkspace {
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.git.waitUntilIdle()
        await live.workspace.terminal.activate()
        return live
    }

    @Test func onlyEditsAfterTheBaselineAreListedAndOpenTheirDiff() async throws {
        try await withRepository { repository in
            try await repository.run(["switch", "--quiet", "--create", "main"])
            try repository.write("a.txt", "one\n")
            try await repository.run(["add", "."])
            try await repository.run(["commit", "--quiet", "-m", "first"])
            try repository.write("a.txt", "one\nmine\n") // The user's own edit, before the session.
            try repository.write("draft.txt", "untracked before\n")
            let live = await started(repository)
            let terminal = live.workspace.terminal
            let tab = try #require(terminal.selectedTab)
            terminal.startSessionBaseline(for: tab, afterStart: false)
            #expect(await Poll.until { tab.sessionBaseline?.baseline != nil })

            try repository.write("agent file.txt", "fresh\n") // The agent's edits.
            try repository.write("draft.txt", "untracked before\nand after\n")
            live.workspace.git.requestRefresh()
            await live.workspace.git.waitUntilIdle()
            live.workspace.reviewSessionChanges()
            let session = live.workspace.sessionChanges
            await session.waitUntilIdle()
            #expect(session.rows.map(\.path) == ["agent file.txt", "draft.txt"])
            #expect(session.rows.map(\.status) == [.added, .modified])

            session.openPermanently(session.rows[0])
            #expect(await Poll.until { live.workspace.editorTabs.activeTab?.diff != nil })
            let diff = try #require(live.workspace.editorTabs.activeTab?.diff)
            await diff.waitUntilIdle()
            let added = diff.content.document?.unified.rows.filter { $0.kind == .added }.map(\.text)
            #expect(added == ["fresh"])
            #expect(diff.chip == nil)
        }
    }
}
