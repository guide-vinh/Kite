import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The success text's one rule (brief 29B r3 fix 1, F3): the rule alone, then the view both the line and the toast use.
@MainActor
struct CommitSuccessFitTests {
    private static let success = CommitSuccess(
        text: "Committed a9f3c1e · feat(git): branch popup",
        lead: "Committed a9f3c1e",
        tail: " · feat(git): branch popup"
    )

    private let fit = CommitSuccessFit(lead: 100, tail: 80, minimumTail: 30)

    @Test func everythingShowsWhenThereIsRoom() {
        #expect(fit.tailWidth(in: 180) == 80)
        #expect(fit.tailWidth(in: 400) == 80)
        #expect(fit.tailWidth(in: nil) == 80)
    }

    @Test func onlyTheSubjectTruncates() {
        #expect(fit.tailWidth(in: 179) == 79)
        #expect(fit.tailWidth(in: 130) == 30)
    }

    @Test func theSubjectDropsWholeWithoutRoom() {
        #expect(fit.tailWidth(in: 129) == 0)
        #expect(fit.tailWidth(in: 100) == 0)
        #expect(fit.tailWidth(in: 40) == 0)
    }

    @Test func aShortSubjectNeedsOnlyItsOwnWidth() {
        let short = CommitSuccessFit(lead: 100, tail: 12, minimumTail: 30)
        #expect(short.tailWidth(in: 112) == 12)
        #expect(short.tailWidth(in: 111) == 0)
    }

    private func width(of view: some View, in available: CGFloat) -> CGFloat {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: available, height: 100)).width
    }

    private func wholeWidth(_ text: String) -> CGFloat {
        width(of: Text(verbatim: text).uiFont(Typography.commitSuccess).lineLimit(1).fixedSize(), in: 1000)
    }

    @Test func theViewKeepsTheLeadWholeAtEveryWidth() {
        let view = CommitSuccessTextView(success: Self.success)
        let lead = wholeWidth(Self.success.lead)
        let tail = wholeWidth(Self.success.tail)
        let minimum = Layout.commitSuccessTailMinWidth.base
        #expect(abs(width(of: view, in: 1000) - (lead + tail)) < 1, "hugs its text")
        #expect(abs(width(of: view, in: lead + minimum + 10) - (lead + minimum + 10)) < 1, "the subject truncates")
        #expect(abs(width(of: view, in: lead + minimum - 1) - lead) < 1, "the subject drops")
        #expect(abs(width(of: view, in: lead - 20) - lead) < 1, "the lead never gives way")
    }

    @Test func aCommitMakesTheThreeTextsOfOneSentence() {
        let whole = GitCommitText.success("a9f3c1e", subject: "s")
        #expect(GitCommitText.successLead("a9f3c1e") + GitCommitText.successTail("s") == whole)
    }
}
