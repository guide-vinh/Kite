import CoreKit
import Foundation
@testable import Kite
import Testing

/// Amend's rules (brief 29B round 3), each over the recording fake.
@MainActor
struct CommitAmendTests: CommitScenario {
    private let last = FakeGitCommitService.last

    @Test func turningItOnOpensTheCardEveryTime() async {
        let (_, workspace) = await started()
        let model = workspace.commit
        for _ in 1 ... 3 {
            await askAmend(model)
            #expect(model.amendCard != nil)
            model.cancelAmend()
            #expect(model.amendCard == nil)
        }
    }

    @Test(arguments: 0 ..< 3)
    func cancelKeepsTheToggleOffAndTheDraft(way: Int) async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        model.draft = "Mine"
        await askAmend(model)
        #expect(model.draft == "Mine", "nothing changes before the answer")
        switch way {
        case 0: model.cancelAmend()
        case 1: model.dismiss()
        default: workspace.showFindInFiles()
        }
        #expect(!model.isAmending)
        #expect(model.amendCard == nil)
        #expect(model.draft == "Mine")
        await commit(model, message: "Mine")
        #expect(await fixture.commit.calls == [.init(message: "Mine", amend: false)])
    }

    @Test func returnDoesNotConfirm() async {
        let (_, workspace) = await started()
        let model = workspace.commit
        await askAmend(model)
        model.confirm()
        #expect(!model.isAmending)
        #expect(model.amendCard != nil)
        model.cancelAmend()
    }

    @Test func commandReturnConfirmsAndPrefills() async {
        let (_, workspace) = await started()
        let model = workspace.commit
        model.draft = "Mine"
        await askAmend(model)
        #expect(model.confirmAlternate())
        #expect(model.isAmending)
        #expect(model.draft == last.message)
    }

    @Test func turningItOffRestoresThePreviousDraft() async {
        let (_, workspace) = await started()
        let model = workspace.commit
        model.draft = "Mine"
        await askAmend(model)
        model.confirmAmend()
        model.draft = "Edited"
        model.toggleAmend()
        #expect(!model.isAmending)
        #expect(model.draft == "Mine")
    }

    @Test func noAmendWithoutTheConfirmation() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        await askAmend(model)
        model.draft = "Mine"
        model.commit() // ⌘↩ cannot get here with the card up; the state alone must hold.
        await model.waitUntilIdle()
        #expect(await fixture.commit.calls.allSatisfy { !$0.amend })
    }

    @Test func aConfirmedAmendAmendsThenTurnsOff() async {
        let (fixture, workspace) = await started(changes: [])
        let model = workspace.commit
        await askAmend(model)
        model.confirmAmend()
        #expect(model.canCommit, "amend needs nothing staged")
        model.commit()
        await model.waitUntilIdle()
        #expect(await fixture.commit.calls == [.init(message: last.message, amend: true)])
        #expect(!model.isAmending)
        #expect(model.draft.isEmpty)
    }

    @Test func aRejectedAmendStaysOnAndKeepsTheMessage() async {
        let (fixture, workspace) = await started { await $0.setFailure(.commitFailed(output: "no")) }
        let model = workspace.commit
        await askAmend(model)
        model.confirmAmend()
        model.commit()
        await model.waitUntilIdle()
        #expect(await fixture.commit.calls.count == 1)
        #expect(model.isAmending)
        #expect(model.draft == last.message)
    }

    @Test func aHeadThatMovedIsNotAmended() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        await askAmend(model)
        model.confirmAmend()
        let other = GitCommitSummary(oid: "other", shortOID: "other", subject: "s", message: "s")
        await fixture.commit.setLast(.success(other))
        model.commit()
        await model.waitUntilIdle()
        #expect(await fixture.commit.calls.isEmpty)
        #expect(!model.isAmending)
        #expect(model.draft == last.message, "the text stays")
        #expect(model.failure?.title == .amendStale)
        #expect(GitCommitText.amendStale() == "The last commit changed. Turn Amend on again to review it.")
    }

    @Test func aPushedCommitDisablesTheToggle() async {
        let (fixture, workspace) = await started(aheadBehind: GitAheadBehind(ahead: 0, behind: 0))
        let model = workspace.commit
        #expect(model.amendAvailability == .pushed)
        #expect(!model.canToggleAmend)
        await askAmend(model)
        #expect(model.amendCard == nil)
        #expect(await fixture.commit.lastCommitCalls == 0)
    }

    @Test(arguments: [GitOperation.merging, .rebasing])
    func anOperationDisablesItWithoutAPushedClaim(operation: GitOperation) async {
        let (_, workspace) = await started(aheadBehind: GitAheadBehind(ahead: 0, behind: 0), operation: operation)
        #expect(workspace.commit.amendAvailability == .unavailable)
        #expect(!workspace.commit.canToggleAmend)
    }

    @Test func anUnbornBranchDisablesItWithoutAPushedClaim() async {
        let (_, workspace) = await started(head: .unborn(name: "main"), aheadBehind: nil)
        #expect(workspace.commit.amendAvailability == .unavailable)
        #expect(!workspace.commit.canToggleAmend)
    }

    @Test func aPushWhileOnTurnsItOffAndRestoresTheDraft() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        model.draft = "Mine"
        await askAmend(model)
        model.confirmAmend()
        let pushed = GitStatusFactory.status(
            aheadBehind: GitAheadBehind(ahead: 0, behind: 0), changes: [stagedChange]
        )
        await fixture.git.setResult(.success(pushed))
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        #expect(!model.isAmending)
        #expect(model.draft == "Mine")
    }

    @Test func theCardNamesTheCommitAndTheCount() async {
        let (_, workspace) = await started()
        await askAmend(workspace.commit)
        let card = workspace.commit.amendCard
        #expect(card == GitAmendCard(shortOID: "a1b2c3d", subject: "feat(rail): active plate on glass", ahead: 2))
        let english = Locale(identifier: "en")
        #expect(card?.title(locale: english) == "Amend the last commit?")
        #expect(card?.message(locale: english) == """
        a1b2c3d “feat(rail): active plate on glass” will be replaced by a new commit with the staged changes and \
        this message. The branch is 2 commits ahead, so nothing published changes.
        """)
    }

    @Test func oneCommitAheadIsSingular() async {
        let (_, workspace) = await started(aheadBehind: GitAheadBehind(ahead: 1, behind: 0))
        await askAmend(workspace.commit)
        let message = workspace.commit.amendCard?.message(locale: Locale(identifier: "en"))
        #expect(message?.contains("The branch is 1 commit ahead,") == true)
    }

    @Test(arguments: [true, false])
    func withoutAnUpstreamTheCardOmitsTheAheadSentence(detached: Bool) async {
        let head = detached ? GitHead.detached(oid: "abc") : .branch(name: "main", oid: "abc")
        let (_, workspace) = await started(head: head, aheadBehind: nil)
        await askAmend(workspace.commit)
        #expect(workspace.commit.amendCard?.message(locale: Locale(identifier: "en")) == """
        a1b2c3d “feat(rail): active plate on glass” will be replaced by a new commit with the staged changes and this \
        message.
        """)
    }

    @Test func aFailedReadShowsInTheCardAndLeavesItOff() async {
        let (_, workspace) = await started { await $0.setLast(.failure(.gitNotFound)) }
        await askAmend(workspace.commit)
        #expect(!workspace.commit.isAmending)
        #expect(workspace.commit.amendCard == nil)
        #expect(workspace.commit.failure?.title == .error(.gitNotFound))
    }

    @Test func theToggleIsLockedWhileACommitRuns() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        await fixture.commit.hold()
        model.draft = "Subject"
        model.commit()
        #expect(!model.canToggleAmend)
        model.toggleAmend()
        #expect(model.amend.phase == .off)
        await fixture.commit.release()
        await model.waitUntilIdle()
    }
}
