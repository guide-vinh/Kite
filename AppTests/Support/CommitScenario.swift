import CoreKit
import Foundation
@testable import Kite
import Testing

/// A workspace over fakes for the commit area's tests: a status, then the area's model.
@MainActor
protocol CommitScenario {}

extension CommitScenario {
    var stagedChange: GitFileChange {
        GitStatusFactory.change("s.txt", index: .modified)
    }

    func started(
        changes: [GitFileChange]? = nil,
        head: GitHead = .branch(name: "main", oid: "abc"),
        aheadBehind: GitAheadBehind? = GitAheadBehind(ahead: 2, behind: 0),
        operation: GitOperation = .none,
        before: (FakeGitCommitService) async -> Void = { _ in }
    ) async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        let status = GitStatusFactory.status(
            head: head, aheadBehind: aheadBehind, changes: changes ?? [stagedChange], operation: operation
        )
        let fixture = WorkspaceFixture(gitResult: .success(status), watcher: FakeFileWatcher(finishesAtOnce: true))
        await before(fixture.commit)
        let workspace = fixture.makeWorkspace(project: GitStatusFactory.root)
        await workspace.start()
        await workspace.commit.waitUntilIdle()
        return (fixture, workspace)
    }

    /// Commits and waits for the end of it.
    func commit(_ model: CommitViewModel, message: String) async {
        model.draft = message
        model.commit()
        await model.waitUntilIdle()
    }

    /// Asks and waits for the card.
    func askAmend(_ model: CommitViewModel) async {
        model.toggleAmend()
        await model.waitUntilIdle()
    }
}
