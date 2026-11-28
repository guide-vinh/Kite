import CoreGraphics
import CoreKit
@testable import Kite
import Testing

/// The pure rules of the commit area: Amend's availability, the button's enablement, the output's cap and the fit.
struct CommitRulesTests {
    private typealias Factory = GitStatusFactory

    private func presentation(
        head: GitHead = .branch(name: "main", oid: "abc"),
        aheadBehind: GitAheadBehind? = nil,
        changes: [GitFileChange] = [],
        operation: GitOperation = .none
    ) -> GitStatusPresentation {
        GitStatusPresentation(
            status: Factory.status(head: head, aheadBehind: aheadBehind, changes: changes, operation: operation)
        )
    }

    // MARK: Amend availability

    @Test func aheadOfAnUpstreamIsAvailable() {
        let state = presentation(aheadBehind: GitAheadBehind(ahead: 2, behind: 1))
        #expect(CommitAmendAvailability(presentation: state) == .available(ahead: 2))
    }

    @Test func nothingAheadOfAnUpstreamIsPushed() {
        let state = presentation(aheadBehind: GitAheadBehind(ahead: 0, behind: 3))
        #expect(CommitAmendAvailability(presentation: state) == .pushed)
    }

    @Test func noUpstreamAndDetachedSayNothingAboutAhead() {
        #expect(CommitAmendAvailability(presentation: presentation()) == .available(ahead: nil))
        let detached = presentation(head: .detached(oid: "abc"))
        #expect(CommitAmendAvailability(presentation: detached) == .available(ahead: nil))
    }

    @Test func unbornAndOperationsAreUnavailableWithNoPushedClaim() {
        #expect(CommitAmendAvailability(presentation: presentation(head: .unborn(name: "main"))) == .unavailable)
        for operation in [GitOperation.merging, .rebasing] {
            let state = presentation(aheadBehind: GitAheadBehind(ahead: 0, behind: 0), operation: operation)
            #expect(CommitAmendAvailability(presentation: state) == .unavailable, "\(operation)")
        }
        #expect(CommitAmendAvailability(presentation: nil) == .unavailable)
    }

    // MARK: Button

    private func canCommit(
        message: String = "subject",
        _ state: GitStatusPresentation?,
        isAmending: Bool = false
    ) -> Bool {
        CommitEnablement.canCommit(
            metrics: CommitMessageMetrics(message: message), presentation: state, isAmending: isAmending
        )
    }

    private let staged = Factory.change("s.txt", index: .modified)
    private let unstaged = Factory.change("m.txt", worktree: .modified)
    private let conflicted = Factory.change("c.txt", kind: .unmerged)

    @Test func aSummaryAndAStagedChangeCommit() {
        #expect(canCommit(presentation(changes: [staged])))
    }

    @Test func anEmptySummaryNeverCommits() {
        #expect(!canCommit(message: " \n\nBody", presentation(changes: [staged])))
        #expect(!canCommit(message: "", presentation(changes: [staged]), isAmending: true))
    }

    @Test func nothingStagedDoesNotCommit() {
        #expect(!canCommit(presentation(changes: [unstaged])))
        #expect(!canCommit(presentation()))
        #expect(!canCommit(nil, isAmending: true))
    }

    @Test func amendAndMergeNeedNothingStaged() {
        #expect(canCommit(presentation(changes: [unstaged]), isAmending: true))
        #expect(canCommit(presentation(), isAmending: true))
        #expect(canCommit(presentation(operation: .merging)))
    }

    @Test func aConflictAlwaysBlocks() {
        #expect(!canCommit(presentation(changes: [conflicted, staged], operation: .merging)))
        #expect(!canCommit(presentation(changes: [conflicted, staged]), isAmending: true))
    }

    // MARK: Output cap

    @Test func shortOutputIsUntouched() {
        let output = "  exact\n\twith spaces \n\n"
        #expect(CommitFailure(title: .rejected, output: output).displayedOutput == output)
    }

    @Test func onlyTheFinalNewlineLeavesTheScreen() {
        #expect(CommitFailure(title: .rejected, output: " a\n\n b \n\n").visibleOutput == " a\n\n b \n")
        #expect(CommitFailure(title: .rejected, output: "a").visibleOutput == "a")
    }

    @Test func longOutputIsCutForDisplayOnly() {
        let output = String(repeating: "x", count: Limits.hookOutputBytes + 10)
        let failure = CommitFailure(title: .rejected, output: output)
        #expect(failure.displayedOutput?.utf8.count == Limits.hookOutputBytes)
        #expect(failure.output == output)
    }

    @Test func theCutFallsBetweenCharacters() {
        #expect(CommitFailure.capped("ab🪁cd", maxBytes: 4) == "ab")
        #expect(CommitFailure.capped("ab🪁cd", maxBytes: 6) == "ab🪁")
        #expect(CommitFailure.capped("ab", maxBytes: 2) == "ab")
    }

    // MARK: Fit

    @Test func theFieldGrowsToItsLimitWhenThereIsRoom() {
        let fit = CommitAreaFit(content: 150, field: 76, output: 0)
        #expect(fit.fieldMaxHeight(room: 600, minimum: 76, limit: 160) == 160)
    }

    @Test func theFieldStopsAtWhatTheOtherPartsLeave() {
        let fit = CommitAreaFit(content: 150, field: 76, output: 0)
        #expect(fit.fieldMaxHeight(room: 180, minimum: 76, limit: 160) == 106)
        #expect(fit.fieldMaxHeight(room: 100, minimum: 76, limit: 160) == 76)
    }

    @Test func theOutputTakesWhatIsLeftBetweenItsBounds() {
        let fit = CommitAreaFit(content: 300, field: 76, output: 100)
        #expect(fit.outputMaxHeight(room: 1000, minimum: 40, limit: 120) == 120)
        #expect(fit.outputMaxHeight(room: 280, minimum: 40, limit: 120) == 80)
        #expect(fit.outputMaxHeight(room: 100, minimum: 40, limit: 120) == 40)
    }
}
