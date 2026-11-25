import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G5, `WorktreeSessionLauncher` over fakes: the sheet opens with the context, a submodule or a failed read is
/// reported, Create opens the worktree as a project (through the presenter, or placed from the system) and starts its
/// AI tab at once or when its workspace is made (only the latest request waits), and a base that was not recorded
/// still opens the project with a notice.
@MainActor
struct WorktreeSessionLauncherTests {
    private final class Recorder {
        var placed: [URL] = []
        var started: [URL] = []
        var workspaces: Set<URL> = []
        var notices: [(URL, GitError)] = []
        var changed: [[URL]] = []
    }

    private let opener = FakeProjectFolderOpener()
    private let recorder = Recorder()

    private func launcher(_ service: FakeWorktreeService) -> WorktreeSessionLauncher {
        let recorder = recorder
        return WorktreeSessionLauncher(.init(
            service: { service },
            opener: opener,
            placeFromSystem: { recorder.placed.append($0) },
            startSession: { url in
                guard recorder.workspaces.contains(url) else {
                    return false
                }
                recorder.started.append(url)
                return true
            },
            showNotice: { recorder.notices.append(($0, $1)) },
            worktreesChanged: { recorder.changed.append($0) },
            logger: Logger(subsystem: "kite.tests", category: "WorktreeSessionLauncherTests")
        ))
    }

    private func service(add: Result<GitWorktree, GitError>? = .success(WorktreeFixtures.linkedWorktree()))
        async -> FakeWorktreeService
    {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        await service.script(add: add)
        return service
    }

    @Test func beginShowsTheSheetForTheProject() async throws {
        let launcher = await launcher(service())
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: WorkspaceErrorReporter())
        let prompt = try #require(launcher.prompt)
        #expect(prompt.project == WorktreeFixtures.main)
        #expect(prompt.name == "ai-session-1")
        launcher.cancel()
        #expect(launcher.prompt == nil)
    }

    @Test func aSubmoduleOrAFailedReadIsReportedAndNoSheetOpens() async {
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context(isSubmodule: true)))
        let launcher = launcher(service)
        let errors = WorkspaceErrorReporter()
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: errors)
        #expect(launcher.prompt == nil)
        #expect(errors.message == GitError.worktreeInSubmodule.localizedDescription)
        await service.script(context: .failure(.notARepository))
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: errors)
        #expect(errors.message == GitError.notARepository.localizedDescription)
    }

    @Test func createOpensTheWorktreeAndStartsItsTabAtOnceWhenOpen() async throws {
        let launcher = await launcher(service())
        recorder.workspaces = [WorktreeFixtures.linked]
        let presenter = FakeProjectPresenter()
        await launcher.begin(from: WorktreeFixtures.main, presenter: presenter, errors: WorkspaceErrorReporter())
        try await #require(launcher.prompt).create()
        #expect(await waitUntil { recorder.started == [WorktreeFixtures.linked] })
        #expect(launcher.prompt == nil, "the sheet closed")
        #expect(opener.opened == [WorktreeFixtures.linked])
        #expect(presenter.presented == [WorktreeFixtures.linked])
        #expect(recorder.placed.isEmpty)
        #expect(recorder.notices.isEmpty)
        #expect(recorder.changed.contains([WorktreeFixtures.main]), "the origin's facts are read again")
    }

    /// A new window: the tab starts when the registry makes the workspace; only the latest request waits.
    @Test func aPendingTabStartsWhenItsWorkspaceIsMadeOnlyTheLatest() async throws {
        let service = await service()
        let launcher = launcher(service)
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: nil)
        try await #require(launcher.prompt).create()
        #expect(await waitUntil { recorder.placed == [WorktreeFixtures.linked] })
        #expect(recorder.started.isEmpty)
        let second = WorktreeFixtures.container.appending(path: "ai-session-2", directoryHint: .isDirectory)
        await service.script(add: .success(GitWorktree(path: second, head: nil, branch: "ai-session-2", isMain: false)))
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: nil)
        try await #require(launcher.prompt).create()
        #expect(await waitUntil { recorder.placed.count == 2 })
        recorder.workspaces = [WorktreeFixtures.linked, second]
        launcher.workspaceCreated(WorktreeFixtures.linked)
        #expect(recorder.started.isEmpty, "the older request no longer waits")
        launcher.workspaceCreated(second)
        launcher.workspaceCreated(second)
        #expect(recorder.started == [second])
    }

    @Test func aBaseThatWasNotRecordedOpensTheProjectWithANotice() async throws {
        let launcher = await launcher(service(add: .failure(.worktreeBaseNotRecorded)))
        recorder.workspaces = [WorktreeFixtures.linked]
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: nil)
        try await #require(launcher.prompt).create()
        #expect(await waitUntil { recorder.started == [WorktreeFixtures.linked] })
        #expect(recorder.notices.map(\.1) == [.worktreeBaseNotRecorded])
        #expect(recorder.notices.map(\.0) == [WorktreeFixtures.linked])
    }

    @Test func aWorktreeThatDoesNotOpenIsReportedInTheCallingWindow() async throws {
        let launcher = await launcher(service())
        opener.failure = .notFound(path: WorktreeFixtures.linked.path(percentEncoded: false))
        let errors = WorkspaceErrorReporter()
        await launcher.begin(from: WorktreeFixtures.main, presenter: nil, errors: errors)
        try await #require(launcher.prompt).create()
        #expect(await waitUntil { errors.message != nil })
        #expect(recorder.started.isEmpty)
        #expect(recorder.placed.isEmpty)
    }
}
