import CoreKit
@testable import Kite
import Testing

/// The switch flow's state machine (git spec §3).
struct BranchSwitchFlowTests {
    private let main = BranchSwitchTarget(name: "main", action: .existing)
    private let files = ["a.txt", "b.txt"]

    private func flow(after events: BranchSwitchEvent...) -> BranchSwitchFlow {
        var flow = BranchSwitchFlow()
        for event in events {
            flow.apply(event)
        }
        return flow
    }

    private var refused: BranchSwitchFlow {
        flow(after: .start(main), .failed(.wouldOverwrite(files: files)))
    }

    @Test func startRunsTheSwitchWithoutShowingAnything() {
        var flow = BranchSwitchFlow()
        #expect(flow.apply(.start(main)) == .run(main))
        #expect(flow.phase == .switching(main, showsProgress: false))
        #expect(flow.phase.showsList)
        #expect(!flow.phase.showsProgress)
    }

    @Test func theProgressCardComesOnlyAfterTheDelay() {
        let flow = flow(after: .start(main), .progressDelayElapsed)
        #expect(flow.phase == .switching(main, showsProgress: true))
        #expect(!flow.phase.showsList)
        #expect(flow.phase.showsProgress)
    }

    @Test func successCloses() {
        #expect(flow(after: .start(main), .succeeded).phase == .closed)
    }

    @Test func aRefusalListsTheFiles() {
        #expect(refused.phase == .refused(main, files: files))
    }

    @Test func aSwitchFailureCarriesGitsOutput() {
        let flow = flow(after: .start(main), .failed(.switchFailed(output: "fatal: locked")))
        guard case let .failed(target, _, output) = flow.phase else {
            Issue.record("expected failed, got \(flow.phase)")
            return
        }
        #expect(target == main)
        #expect(output == "fatal: locked")
    }

    @Test func anotherErrorCarriesItsDescriptionAndNoOutput() {
        let error = GitError.branchNotFound(name: "main")
        let flow = flow(after: .start(main), .failed(error))
        #expect(flow.phase == .failed(main, failure: GitStepFailure(error: error, step: main.step), output: nil))
        #expect(BranchPopupText.failure(error, during: .switching) == error.errorDescription)
    }

    @Test func escStopsARunningSwitch() {
        var flow = flow(after: .start(main))
        #expect(flow.apply(.cancel) == .cancelRunning)
        #expect(flow.phase == .closed)
    }

    /// A result that arrives after Cancel changes nothing.
    @Test func aLateResultIsIgnored() {
        var flow = flow(after: .start(main), .cancel)
        flow.apply(.failed(.commandFailed(exitCode: 1)))
        #expect(flow.phase == .closed)
    }

    @Test func cancelOnTheRefusedCardCloses() {
        var flow = refused
        #expect(flow.apply(.cancel) == nil)
        #expect(flow.phase == .closed)
    }

    @Test func askingToStashRunsNothing() {
        var flow = refused
        #expect(flow.apply(.requestStash) == nil)
        #expect(flow.phase == .confirmStash(main, files: files))
    }

    @Test func cancelOnTheConfirmationGoesBackToTheRefusedCard() {
        var flow = refused
        flow.apply(.requestStash)
        #expect(flow.apply(.cancel) == nil)
        #expect(flow.phase == .refused(main, files: files))
    }

    @Test func onlyTheConfirmationRunsTheStash() {
        var flow = refused
        #expect(flow.apply(.confirmStash) == nil, "not from the refused card")
        #expect(flow.phase == .refused(main, files: files))
        flow.apply(.requestStash)
        #expect(flow.apply(.confirmStash) == .stashAndSwitch(main))
        #expect(flow.phase == .stashing(main, showsProgress: false))
    }

    @Test func aRunningStashIsNotStoppedHalfway() {
        var flow = refused
        flow.apply(.requestStash)
        flow.apply(.confirmStash)
        #expect(flow.apply(.cancel) == nil)
        #expect(flow.phase == .stashing(main, showsProgress: false))
    }

    @Test func aStashThatSwitchesCloses() {
        var flow = refused
        flow.apply(.requestStash)
        flow.apply(.confirmStash)
        flow.apply(.succeeded)
        #expect(flow.phase == .closed)
    }

    @Test func aFailedSwitchAfterTheStashSaysTheStashIsKept() {
        var flow = refused
        flow.apply(.requestStash)
        flow.apply(.confirmStash)
        flow.apply(.failed(.switchFailedAfterStash))
        #expect(flow.phase == .stashKept(main))
    }

    @Test func retryIsAPlainSwitchEvenAfterAStash() {
        var flow = refused
        flow.apply(.requestStash)
        flow.apply(.confirmStash)
        flow.apply(.failed(.switchFailedAfterStash))
        #expect(flow.apply(.retry) == .run(main))
        #expect(flow.phase == .switching(main, showsProgress: false))
    }

    @Test func retryDoesNothingOnTheRefusedCard() {
        var flow = refused
        #expect(flow.apply(.retry) == nil)
        #expect(flow.phase == .refused(main, files: files))
    }

    @Test func aSecondStartWhileRunningIsIgnored() {
        var flow = flow(after: .start(main))
        #expect(flow.apply(.start(BranchSwitchTarget(name: "other", action: .existing))) == nil)
        #expect(flow.phase == .switching(main, showsProgress: false))
    }
}
