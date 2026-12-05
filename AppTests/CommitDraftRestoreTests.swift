import CoreKit
import Foundation
@testable import Kite
import Testing

/// STATEFIX: the commit message draft comes back after a relaunch, per repository (`CommitViewModel+Draft`); a commit
/// or a cleared field forgets it, an amend's message is never remembered as a draft, and a draft never replaces text
/// already in the field.
@MainActor
struct CommitDraftRestoreTests: CommitScenario {
    private func stored(_ fixture: WorkspaceFixture) -> String? {
        CommitDraftRecord.message(for: GitStatusFactory.root, in: fixture.store.value(for: AppSettings.commitDrafts))
    }

    /// A second workspace over the same settings: the relaunch.
    private func relaunched(_ fixture: WorkspaceFixture) async -> WorkspaceViewModel {
        let workspace = fixture.makeWorkspace(project: GitStatusFactory.root)
        await workspace.start()
        await workspace.commit.waitUntilIdle()
        return workspace
    }

    @Test func theDraftComesBackAfterARelaunch() async {
        let (fixture, workspace) = await started()
        workspace.commit.draft = "feat: half a thought\n\nBody"
        #expect(stored(fixture) == "feat: half a thought\n\nBody")
        let second = await relaunched(fixture)
        #expect(second.commit.draft == "feat: half a thought\n\nBody")
    }

    @Test func aCommitOrAClearedFieldForgetsIt() async {
        let (fixture, workspace) = await started()
        await commit(workspace.commit, message: "Subject")
        #expect(stored(fixture) == nil)
        workspace.commit.draft = "Again"
        workspace.commit.draft = ""
        #expect(stored(fixture) == nil)
        #expect(await relaunched(fixture).commit.draft.isEmpty)
    }

    @Test func anAmendsMessageIsNotADraft() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        model.draft = "Mine"
        await askAmend(model)
        model.confirmAmend()
        model.draft = "Edited amend message"
        #expect(model.isAmending)
        #expect(stored(fixture) == "Mine", "the draft from before the amend")
        #expect(await relaunched(fixture).commit.draft == "Mine")
    }

    @Test func otherRepositoriesKeepTheirsAndAStaleEntryIsHarmless() async {
        let other = URL(filePath: "/elsewhere/repo", directoryHint: .isDirectory)
        let fixture = WorkspaceFixture(
            gitResult: .success(GitStatusFactory.status(changes: [stagedChange])),
            watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        fixture.store.set(
            [CommitDraftRecord(repository: other, message: "theirs")], for: AppSettings.commitDrafts
        )
        let workspace = await relaunched(fixture)
        #expect(workspace.commit.draft.isEmpty, "no draft for this repository")
        workspace.commit.draft = "ours"
        let messages = fixture.store.value(for: AppSettings.commitDrafts).map(\.message)
        #expect(messages == ["ours", "theirs"])
    }

    @Test func anEmptyDraftIsNotStored() {
        let record = CommitDraftRecord(repository: GitStatusFactory.root, message: "")
        #expect(CommitDraftRecord.storing(record, in: [], limit: 3).isEmpty, "an empty draft is not stored")
    }
}
