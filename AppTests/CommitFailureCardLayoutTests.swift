import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The failure card's header in its real view (brief 37 item 8), in the narrowest sidebar: the tightest case.
@MainActor
struct CommitFailureCardLayoutTests {
    private static let oneWord = "Rejected"
    private static let vietnameseTitle = "Commit đã bị từ chối"

    /// The card's width in the narrowest sidebar at `size`: what the renders `hook-*-narrow` show.
    private func cardWidth(at size: UITextSize) -> CGFloat {
        CGFloat(Layout.sidebarMinimumWidth(at: size.scale)) - 2 * size.scale.length(Layout.commitAreaHorizontalPadding)
    }

    private func height(title: String, width: CGFloat, size: UITextSize) -> CGFloat {
        let card = CommitFailureCardView(
            failure: CommitFailure(title: title), maxOutputHeight: { minimum, _ in minimum },
            onOutputHeightChange: { _ in }, edit: {}, copy: {}, dismiss: {}
        )
        .environment(\.uiScale, size.scale)
        .frame(width: width)
        let view = NSHostingView(rootView: card)
        view.setFrameSize(view.fittingSize)
        view.layoutSubtreeIfNeeded()
        return view.fittingSize.height
    }

    @Test(arguments: [UITextSize.small, .medium, .large, .extraLarge])
    func theTitleStaysOnOneLineAtTheNarrowestSidebar(size: UITextSize) {
        let width = cardWidth(at: size)
        let oneLine = height(title: Self.oneWord, width: width, size: size)
        #expect(height(title: GitCommitText.rejectedTitle(), width: width, size: size) == oneLine)
        #expect(height(title: Self.vietnameseTitle, width: width, size: size) == oneLine)
    }

    @Test func aTitleTooLongForTheCardStillWraps() {
        let size = UITextSize.extraLarge
        let width = cardWidth(at: size)
        let long = String(repeating: GitCommitText.rejectedTitle() + " ", count: 3)
        #expect(height(title: long, width: width, size: size) > height(title: Self.oneWord, width: width, size: size))
    }
}
