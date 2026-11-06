import CoreKit
import Foundation
@testable import Kite
import os

/// A branch popup over a fake service and a git panel that has read `result`. Delays are short, so a test can wait for
/// the loading rows and the progress card.
@MainActor
struct BranchPopupFixture {
    static let delay: Duration = .milliseconds(20)

    let service: FakeBranchService
    let popup: BranchPopupViewModel
    let git: GitPanelViewModel
    let status: FakeGitService

    init(branches: [GitBranch] = [], status: GitRepositoryStatus) async {
        await self.init(branches: branches, result: .success(status))
    }

    init(branches: [GitBranch] = [], result: Result<GitRepositoryStatus, GitError>) async {
        service = FakeBranchService(branches: branches)
        status = FakeGitService(result: result)
        git = GitPanelViewModel(
            projectRoot: GitStatusFactory.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        git.attach(status)
        await git.waitUntilIdle()
        popup = BranchPopupViewModel(
            projectRoot: GitStatusFactory.root, git: git, logger: WorkspaceFixture.logger, progressDelay: Self.delay
        )
        popup.attach(service)
    }

    /// Opens the popup and waits for its list.
    func open() async {
        popup.present()
        await popup.loadTask?.value
    }
}
