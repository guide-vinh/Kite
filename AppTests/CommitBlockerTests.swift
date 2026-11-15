import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX2-24: why the commit button is disabled, in `CommitEnablement`'s order, with its text in English and Vietnamese;
/// and the disabled primary button's neutral plate.
struct CommitBlockerTests {
    private typealias Factory = GitStatusFactory

    private let staged = Factory.change("s.txt", index: .modified)
    private let unstaged = Factory.change("m.txt", worktree: .modified)
    private let conflicted = Factory.change("c.txt", kind: .unmerged)

    private func presentation(
        changes: [GitFileChange] = [], operation: GitOperation = .none
    ) -> GitStatusPresentation {
        GitStatusPresentation(status: Factory.status(changes: changes, operation: operation))
    }

    private func blocker(
        _ state: GitStatusPresentation?, message: String = "subject", isAmending: Bool = false
    ) -> CommitBlocker? {
        CommitBlocker(metrics: CommitMessageMetrics(message: message), presentation: state, isAmending: isAmending)
    }

    @Test func eachReasonInOrder() {
        #expect(blocker(nil) == .noStatus)
        #expect(blocker(presentation(changes: [conflicted, staged]), message: "") == .conflicts(1))
        #expect(blocker(presentation(changes: [staged]), message: "") == .emptySummary)
        #expect(blocker(presentation(changes: [unstaged])) == .nothingStaged)
        #expect(blocker(presentation(changes: [staged])) == nil)
        #expect(blocker(presentation(), isAmending: true) == nil)
        #expect(blocker(presentation(operation: .merging)) == nil)
    }

    /// The blocker and `CommitEnablement` never disagree.
    @Test func enablementIsNoBlocker() {
        let states: [GitStatusPresentation?] = [
            nil, presentation(), presentation(changes: [staged]), presentation(changes: [unstaged]),
            presentation(changes: [conflicted, staged], operation: .merging), presentation(operation: .merging),
        ]
        for state in states {
            for message in ["", "subject"] {
                for isAmending in [false, true] {
                    let metrics = CommitMessageMetrics(message: message)
                    let can = CommitEnablement.canCommit(metrics: metrics, presentation: state, isAmending: isAmending)
                    #expect(can == (blocker(state, message: message, isAmending: isAmending) == nil))
                }
            }
        }
    }

    @Test func reasonsInEnglishAndVietnamese() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "en")
        #expect(CommitBlocker.conflicts(1).reason(bundle: english, locale: locale) == "Resolve 1 conflict first.")
        #expect(CommitBlocker.conflicts(3).reason(bundle: english, locale: locale) == "Resolve 3 conflicts first.")
        #expect(CommitBlocker.nothingStaged.reason(bundle: english, locale: locale) == "Stage a change to commit.")
        #expect(CommitBlocker.emptySummary.reason(bundle: english, locale: locale) == "Write a summary line to commit.")
        #expect(CommitBlocker.noStatus.reason(bundle: english, locale: locale) == nil)
        let vi = Locale(identifier: "vi")
        #expect(CommitBlocker.conflicts(2).reason(bundle: vietnamese, locale: vi) == "Hãy giải quyết 2 xung đột trước.")
        let nothingStaged = CommitBlocker.nothingStaged.reason(bundle: vietnamese, locale: vi)
        #expect(nothingStaged == "Hãy stage một thay đổi để commit.")
    }

    /// Conflicts and nothing staged also show under the button; an empty summary is the tooltip only.
    @Test func whichReasonsShowALine() {
        #expect(CommitBlocker.conflicts(1).showsLine)
        #expect(CommitBlocker.nothingStaged.showsLine)
        #expect(!CommitBlocker.emptySummary.showsLine)
        #expect(!CommitBlocker.noStatus.showsLine)
    }

    /// The disabled primary button is a neutral plate with an edge and the disabled text, no shadow; enabled and
    /// pressed keep the blue fills.
    @Test func disabledPrimaryButtonIsNeutral() {
        let disabled = PrimaryButtonLook(isEnabled: false, isPressed: false)
        #expect(disabled == .disabled)
        #expect(PrimaryButtonLook(isEnabled: false, isPressed: true) == .disabled)
        #expect(disabled.fill == .tabStripBackground)
        #expect(disabled.edge == .separator)
        #expect(disabled.usesDisabledText)
        #expect(!disabled.castsShadow)
        let normal = PrimaryButtonLook(isEnabled: true, isPressed: false)
        #expect(normal.fill == .primaryButtonFill && normal.edge == nil)
        #expect(normal.castsShadow && !normal.usesDisabledText)
        let pressed = PrimaryButtonLook(isEnabled: true, isPressed: true)
        #expect(pressed.fill == .selectionFill && !pressed.castsShadow)
    }
}
