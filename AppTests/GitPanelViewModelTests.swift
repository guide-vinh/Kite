import CoreKit
import Foundation
@testable import Kite
import Testing

@MainActor
struct GitPanelViewModelTests {
    private let project = URL(filePath: "/repo", directoryHint: .isDirectory)
    private let errors = WorkspaceErrorReporter()

    private func makePanel() -> GitPanelViewModel {
        GitPanelViewModel(projectRoot: project, errors: errors, logger: WorkspaceFixture.logger)
    }

    @Test func waitsForTheEnvironmentUntilAttached() async {
        let panel = makePanel()
        panel.requestRefresh()
        await panel.waitUntilIdle()
        #expect(panel.state == .waitingForEnvironment)
    }

    @Test func attachShowsTheStatus() async {
        let status = GitStatusFactory.status(changes: [GitStatusFactory.change("a.txt", kind: .untracked)])
        let service = FakeGitService(result: .success(status))
        let panel = makePanel()
        var roots: [URL?] = []
        panel.onRepositoryRootChange = { roots.append($0) }
        panel.attach(service)
        await panel.waitUntilIdle()
        #expect(panel.state == .ready(GitStatusPresentation(status: status)))
        #expect(panel.changedFileCount == 1)
        #expect(roots == [GitStatusFactory.root])
        #expect(await service.calls == [project])
    }

    @Test func notARepositoryShowsEmptyStateWithoutBanner() async {
        let panel = makePanel()
        var roots: [URL?] = []
        panel.onRepositoryRootChange = { roots.append($0) }
        panel.attach(FakeGitService(result: .failure(.notARepository)))
        await panel.waitUntilIdle()
        #expect(panel.state == .notARepository)
        #expect(errors.message == nil)
        #expect(roots == [nil])
    }

    @Test func otherErrorGoesToBannerAndKeepsLastStatus() async {
        let status = GitStatusFactory.status(head: .branch(name: "dev", oid: "abc"))
        let service = FakeGitService(result: .success(status))
        let panel = makePanel()
        panel.attach(service)
        await panel.waitUntilIdle()
        await service.setResult(.failure(.commandFailed(exitCode: 128)))
        panel.requestRefresh()
        await panel.waitUntilIdle()
        #expect(panel.state == .ready(GitStatusPresentation(status: status)))
        #expect(errors.message == GitError.commandFailed(exitCode: 128).errorDescription)
        #expect(errors.message != nil)
    }

    @Test func firstStatusErrorShowsUnavailable() async {
        let panel = makePanel()
        panel.attach(FakeGitService(result: .failure(.gitNotFound)))
        await panel.waitUntilIdle()
        #expect(panel.state == .unavailable)
        #expect(errors.message == GitError.gitNotFound.errorDescription)
    }

    @Test func rapidRequestsWhileOneIsInFlightCauseExactlyOneFollowUp() async {
        let service = FakeGitService(result: .success(GitStatusFactory.status()))
        await service.hold()
        let panel = makePanel()
        panel.attach(service)
        #expect(await Poll.until { await service.callCount == 1 })
        #expect(panel.state == .loading)
        for _ in 0 ..< 10 {
            panel.requestRefresh()
        }
        await service.release()
        await panel.waitUntilIdle()
        #expect(await service.callCount == 2)
        panel.requestRefresh()
        await panel.waitUntilIdle()
        #expect(await service.callCount == 3)
    }
}
