import CoreKit
import Foundation
@testable import Kite
import Testing

/// The merge message's rules over the fake: once per merge, into an empty field, never over typed text.
@MainActor
struct CommitMergeMessageTests: CommitScenario {
    private static let message = "Merge branch 'other'"
    private let conflict = GitStatusFactory.change("c.txt", kind: .unmerged)

    private func set(_ operation: GitOperation, in fixture: WorkspaceFixture, workspace: WorkspaceViewModel) async {
        let status = GitStatusFactory.status(changes: [stagedChange], operation: operation)
        await fixture.git.setResult(.success(status))
        workspace.git.requestRefresh()
        await workspace.commit.waitUntilIdle()
    }

    private func merging() async -> (fixture: WorkspaceFixture, workspace: WorkspaceViewModel) {
        await started(changes: [conflict], operation: .merging) {
            await $0.setMergeMessage(.success(Self.message))
        }
    }

    @Test func anEmptyFieldIsPrefilled() async {
        let (_, workspace) = await merging()
        #expect(workspace.commit.draft == Self.message)
    }

    @Test func aConflictStillBlocksThePrefilledMessage() async {
        let (fixture, workspace) = await merging()
        #expect(!workspace.commit.canCommit)
        workspace.commit.commit()
        await workspace.commit.waitUntilIdle()
        #expect(await fixture.commit.calls.isEmpty)
    }

    @Test func typedTextIsNeverReplaced() async {
        let (fixture, workspace) = await started { await $0.setMergeMessage(.success(Self.message)) }
        workspace.commit.draft = "Mine"
        await set(.merging, in: fixture, workspace: workspace)
        #expect(workspace.commit.draft == "Mine")
    }

    @Test func aFieldClearedDuringTheMergeStaysClear() async {
        let (_, workspace) = await merging()
        workspace.commit.draft = ""
        workspace.git.requestRefresh()
        await workspace.commit.waitUntilIdle()
        #expect(workspace.commit.draft.isEmpty)
    }

    @Test func aFieldEmptiedAfterTypedTextIsNotFilledInTheSameMerge() async {
        let (fixture, workspace) = await started { await $0.setMergeMessage(.success(Self.message)) }
        workspace.commit.draft = "Mine"
        await set(.merging, in: fixture, workspace: workspace)
        workspace.commit.draft = ""
        await set(.merging, in: fixture, workspace: workspace)
        #expect(workspace.commit.draft.isEmpty)
    }

    @Test func theNextMergeFillsAgain() async {
        let (fixture, workspace) = await merging()
        await set(.none, in: fixture, workspace: workspace)
        #expect(workspace.commit.draft.isEmpty, "an unedited merge message goes with its merge")
        await set(.merging, in: fixture, workspace: workspace)
        #expect(workspace.commit.draft == Self.message)
    }

    @Test func anEditedMessageOutlivesAnAbortedMerge() async {
        let (fixture, workspace) = await merging()
        workspace.commit.draft = Self.message + " with my words"
        await set(.none, in: fixture, workspace: workspace)
        #expect(workspace.commit.draft == Self.message + " with my words")
    }

    @Test func noFileFillsNothing() async {
        let (_, workspace) = await started(changes: [conflict], operation: .merging)
        #expect(workspace.commit.draft.isEmpty)
        #expect(workspace.commit.failure == nil)
    }

    @Test func onlyAMergeReadsTheMessage() async {
        let (_, workspace) = await started(changes: [conflict], operation: .rebasing) {
            await $0.setMergeMessage(.success(Self.message))
        }
        #expect(workspace.commit.draft.isEmpty)
    }

    @Test func aFailedReadShowsInTheCard() async {
        let (_, workspace) = await started(changes: [conflict], operation: .merging) {
            await $0.setMergeMessage(.failure(.gitNotFound))
        }
        #expect(workspace.commit.failure?.title == GitError.gitNotFound.errorDescription)
        #expect(workspace.commit.draft.isEmpty)
    }

    @Test func aConcludedMergeCommitsOnceAndClears() async {
        let (fixture, workspace) = await started(changes: [stagedChange], operation: .merging) {
            await $0.setMergeMessage(.success(Self.message))
        }
        workspace.commit.commit()
        await workspace.commit.waitUntilIdle()
        #expect(await fixture.commit.calls == [.init(message: Self.message, amend: false)])
        #expect(workspace.commit.draft.isEmpty)
    }
}
