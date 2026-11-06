import CoreKit
import Foundation
@testable import Kite
import Testing

/// A truncated branch name stays available in full: what the views pass to `.accessibilityLabel` and `.help` holds the
/// whole name. (A hosted window has no accessibility tree without an assistive client, so the models are what is read.)
struct BranchFullNameTests {
    private static let long = "feature/a-very-long-branch-name-that-cannot-fit-in-any-sidebar-or-in-the-popup-row-at-all"

    @Test func theButtonSpeaksTheFullName() throws {
        let status = GitStatusFactory.status(
            head: .branch(name: Self.long, oid: "1a2b3c4d5e6f"), aheadBehind: GitAheadBehind(ahead: 2, behind: 1)
        )
        let line = try #require(SidebarBranchLine(state: .ready(GitStatusPresentation(status: status))))
        #expect(line.accessibilityLabel.contains(Self.long))
    }

    @Test func aRowSpeaksTheFullName() {
        let row = BranchPopupRow(
            kind: .branch, title: Self.long, subject: "subject", date: "2 min ago", isCurrent: false, highlights: []
        )
        #expect(row.accessibilityLabel == "\(Self.long), subject, 2 min ago")
    }

    @Test func aHeadRowHasNoEmptyParts() {
        let row = BranchPopupRow(kind: .head, title: Self.long, subject: "", date: "", isCurrent: true, highlights: [])
        #expect(row.accessibilityLabel == Self.long)
    }

    @Test func theCardTitlesHoldTheFullName() {
        #expect(BranchPopupText.refusedTitle(Self.long).contains(Self.long))
        #expect(BranchPopupText.stashTitle(2, name: Self.long).contains(Self.long))
        #expect(BranchPopupText.progressTitle(Self.long).contains(Self.long))
        #expect(BranchPopupText.createTitle(Self.long).contains(Self.long))
    }
}
