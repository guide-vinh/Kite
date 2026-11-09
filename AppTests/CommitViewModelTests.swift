import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The commit area over recording fakes: commit, success, failure.
@MainActor
struct CommitViewModelTests: CommitScenario {
    private static let secret = "secret-hook-output: do not log"

    @Test func aCommitSendsTheDraftAndClearsTheField() async {
        let (fixture, workspace) = await started()
        await commit(workspace.commit, message: "Subject\n\nBody")
        #expect(await fixture.commit.calls == [.init(message: "Subject\n\nBody", amend: false)])
        #expect(workspace.commit.draft.isEmpty)
        #expect(workspace.commit.failure == nil)
    }

    @Test func aDisabledCommitRunsNothing() async {
        let (fixture, workspace) = await started(changes: [GitStatusFactory.change("m.txt", worktree: .modified)])
        await commit(workspace.commit, message: "Subject")
        #expect(await fixture.commit.calls.isEmpty)
        #expect(workspace.commit.draft == "Subject")
    }

    @Test func aDoubleCommitRunsOnce() async {
        let (fixture, workspace) = await started()
        let model = workspace.commit
        await fixture.commit.hold()
        model.draft = "Subject"
        model.commit()
        #expect(model.isCommitting)
        #expect(!model.canCommit)
        model.commit()
        model.commit()
        await fixture.commit.release()
        await model.waitUntilIdle()
        #expect(await fixture.commit.calls.count == 1)
        #expect(!model.isCommitting)
    }

    @Test func theDraftSurvivesARefresh() async {
        let (_, workspace) = await started()
        workspace.commit.draft = "Half a thought"
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        #expect(workspace.commit.draft == "Half a thought")
    }

    @Test func theDraftSurvivesATabSwitch() async {
        let (_, workspace) = await started()
        workspace.commit.draft = "Half a thought"
        workspace.sidebarTab = .files
        workspace.sidebarTab = .changes
        #expect(workspace.commit.draft == "Half a thought")
    }

    // MARK: Success

    @Test func successShowsOneTextHoldsAndFades() async {
        let clock = FakeToastClock()
        let fixture = WorkspaceFixture(
            gitResult: .success(GitStatusFactory.status(changes: [stagedChange])),
            watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        let errors = WorkspaceErrorReporter()
        let git = GitPanelViewModel(
            projectRoot: GitStatusFactory.root, errors: errors, logger: Logger(subsystem: "kite.tests", category: "t")
        )
        let model = CommitViewModel(
            git: git, pasteboard: fixture.pasteboard, announcer: fixture.announcer,
            logger: Logger(subsystem: "kite.tests", category: "t"),
            sleep: { await clock.sleep($0) }
        )
        git.attach(fixture.git)
        model.attach(fixture.commit)
        await git.waitUntilIdle()
        await commit(model, message: "feat(git): branch popup\n\nBody")
        #expect(model.success?.text == "Committed a9f3c1e · feat(git): branch popup")
        #expect(await Poll.until { await !clock.requests.isEmpty })
        #expect(await clock.requests == [.seconds(Timing.commitToastFadeIn) + Timing.commitToast])
        await clock.fire()
        #expect(await Poll.until { model.success == nil })
    }

    @Test func theToastTimesAreTheSpecs() {
        #expect(Timing.commitToast == .seconds(4))
        #expect(Timing.commitToastFadeIn == 0.16)
        #expect(Timing.commitToastFadeOut == 0.3)
    }

    // MARK: Failure

    private func failing(with output: String) async -> (WorkspaceFixture, WorkspaceViewModel, [CommitLogEvent]) {
        let (fixture, workspace) = await started { await $0.setFailure(.commitFailed(output: output)) }
        var events: [CommitLogEvent] = []
        workspace.commit.log = { events.append($0) }
        await commit(workspace.commit, message: "Keep me")
        return (fixture, workspace, events)
    }

    @Test func aHookFailureShowsTheOutputAsItCameAndKeepsTheMessage() async throws {
        let output = "  commit-msg: nope\n\tgot: \"x\" \n\n"
        let (_, workspace, _) = await failing(with: output)
        let model = workspace.commit
        let failure = try #require(model.failure)
        #expect(failure.displayedOutput == output)
        #expect(failure.title == "The commit was rejected")
        #expect(failure.message == nil)
        #expect(model.draft == "Keep me")
        #expect(model.success == nil)
        #expect(!model.isCommitting)
    }

    @Test func theOutputReachesNeitherTheLogNorTheBanner() async {
        let (_, workspace, events) = await failing(with: Self.secret)
        #expect(events == [.commitFailed])
        #expect(!events.map(\.rawValue).joined().contains("secret"))
        #expect(workspace.errorMessage == nil)
        #expect(GitError.commitFailed(output: Self.secret).errorDescription?.contains("secret") == false)
    }

    @Test func copyOutputGoesThroughThePasteboardProtocolWhole() async {
        let output = String(repeating: "x", count: Limits.hookOutputBytes + 5)
        let (fixture, workspace, _) = await failing(with: output)
        workspace.commit.copyOutput()
        #expect(fixture.pasteboard.written == [output])
    }

    @Test func editMessageAsksForFocusAndTheCrossDismisses() async {
        let (_, workspace, _) = await failing(with: "x")
        let model = workspace.commit
        model.requestFocus()
        #expect(model.wantsFieldFocus)
        model.dismissFailure()
        #expect(model.failure == nil)
        #expect(model.draft == "Keep me")
    }

    @Test func theNextSuccessDismissesTheCard() async {
        let (fixture, workspace, _) = await failing(with: "x")
        await fixture.commit.setFailure(nil)
        await commit(workspace.commit, message: "Keep me")
        #expect(workspace.commit.failure == nil)
    }

    @Test func aMissingIdentityPutsTheHintAboveTheOutput() async throws {
        let (fixture, workspace) = await started {
            await $0.setFailure(.commitFailed(output: "fatal: who are you"))
            await $0.setIdentity(.success(false))
        }
        await commit(workspace.commit, message: "Keep me")
        let failure = try #require(workspace.commit.failure)
        #expect(failure.message == "Set user.name and user.email in git config.")
        #expect(failure.displayedOutput == "fatal: who are you")
        #expect(await fixture.commit.identityCalls == 1)
    }

    @Test func aFailedIdentityCheckOnlyMeansNoHint() async throws {
        let (_, workspace) = await started {
            await $0.setFailure(.commitFailed(output: "x"))
            await $0.setIdentity(.failure(.gitNotFound))
        }
        await commit(workspace.commit, message: "Keep me")
        #expect(try #require(workspace.commit.failure).message == nil)
    }

    @Test func otherErrorsUseTheirDescriptionInTheSameCard() async throws {
        let (fixture, workspace) = await started { await $0.setFailure(.nothingToCommit) }
        await commit(workspace.commit, message: "Keep me")
        let failure = try #require(workspace.commit.failure)
        #expect(failure.message == GitError.nothingToCommit.errorDescription)
        #expect(failure.output == nil)
        #expect(await fixture.commit.identityCalls == 0, "only after commitFailed")
    }
}
