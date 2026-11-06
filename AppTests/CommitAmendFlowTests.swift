import CoreKit
@testable import Kite
import Testing

/// The Amend toggle's state machine: only the card's confirmation reaches `.on`.
struct CommitAmendFlowTests {
    private let last = FakeGitCommitService.last

    private func asking() -> CommitAmendFlow {
        var flow = CommitAmendFlow()
        flow.apply(.request)
        flow.apply(.loaded(last))
        return flow
    }

    @Test func requestLoadsAndAsks() {
        var flow = CommitAmendFlow()
        #expect(flow.apply(.request) == .loadLastCommit)
        #expect(flow.phase == .loading)
        #expect(flow.amended == nil)
        #expect(flow.apply(.loaded(last)) == nil)
        #expect(flow.asking == last)
        #expect(flow.amended == nil, "asking is not confirmed")
    }

    @Test func confirmingPrefillsAndRemembersTheDraft() {
        var flow = asking()
        #expect(flow.apply(.confirm(draft: "mine")) == .setDraft(last.message))
        #expect(flow.amended == last)
        #expect(flow.apply(.turnOff) == .setDraft("mine"))
        #expect(flow.phase == .off)
    }

    @Test func cancelLeavesItOffAndTheDraftAlone() {
        var flow = asking()
        #expect(flow.apply(.cancel) == nil)
        #expect(flow.phase == .off)
        var loading = CommitAmendFlow()
        loading.apply(.request)
        #expect(loading.apply(.cancel) == nil)
        #expect(loading.phase == .off)
    }

    @Test func aLateAnswerAfterCancelChangesNothing() {
        var flow = asking()
        flow.apply(.cancel)
        flow.apply(.loaded(last))
        #expect(flow.phase == .off)
        #expect(flow.apply(.confirm(draft: "x")) == nil)
        #expect(flow.amended == nil)
    }

    @Test func thereIsNoConfirmWithoutTheCard() {
        var flow = CommitAmendFlow()
        #expect(flow.apply(.confirm(draft: "x")) == nil)
        flow.apply(.request)
        #expect(flow.apply(.confirm(draft: "x")) == nil)
        #expect(flow.amended == nil)
    }

    @Test func noLastCommitTurnsItOff() {
        var flow = CommitAmendFlow()
        flow.apply(.request)
        flow.apply(.loaded(nil))
        #expect(flow.phase == .off)
    }

    @Test func finishKeepsTheField() {
        var flow = asking()
        flow.apply(.confirm(draft: "mine"))
        #expect(flow.apply(.finish) == nil)
        #expect(flow.phase == .off)
    }
}
