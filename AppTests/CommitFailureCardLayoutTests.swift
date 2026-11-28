import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The failure card's header in its real view (brief 37 item 8), in the narrowest sidebar: the tightest case.
@MainActor
struct CommitFailureCardLayoutTests {
    private static let english = Locale(identifier: "en")
    private static let vietnamese = Locale(identifier: "vi")
    /// Wide enough for any title on one line: the height of one title line.
    private static let wideWidth: CGFloat = 2000

    /// The card's width in the narrowest sidebar at `size`: what the renders `hook-*-narrow` show.
    private func cardWidth(at size: UITextSize) -> CGFloat {
        CGFloat(Layout.sidebarMinimumWidth(at: size.scale)) - 2 * size.scale.length(Layout.commitAreaHorizontalPadding)
    }

    private func height(
        title: CommitFailureText, width: CGFloat, size: UITextSize, locale: Locale = Self.english
    ) -> CGFloat {
        let card = CommitFailureCardView(
            failure: CommitFailure(title: title), maxOutputHeight: { minimum, _ in minimum },
            onOutputHeightChange: { _ in }, edit: {}, copy: {}, dismiss: {}
        )
        .environment(\.uiScale, size.scale)
        .environment(\.locale, locale)
        .frame(width: width)
        let view = NSHostingView(rootView: card)
        view.setFrameSize(view.fittingSize)
        view.layoutSubtreeIfNeeded()
        return view.fittingSize.height
    }

    @Test(arguments: [UITextSize.small, .medium, .large, .extraLarge])
    func theTitleStaysOnOneLineAtTheNarrowestSidebar(size: UITextSize) {
        let width = cardWidth(at: size)
        let oneLine = height(title: .rejected, width: Self.wideWidth, size: size)
        #expect(height(title: .rejected, width: width, size: size) == oneLine)
        #expect(height(title: .rejected, width: width, size: size, locale: Self.vietnamese) == oneLine)
    }

    @Test func aTitleTooLongForTheCardStillWraps() {
        let size = UITextSize.extraLarge
        let width = cardWidth(at: size)
        let long = CommitFailureText.error(.snapshotTooLarge(fileCount: 1, totalBytes: 1))
        #expect(height(title: long, width: width, size: size) > height(title: .rejected, width: width, size: size))
    }
}
