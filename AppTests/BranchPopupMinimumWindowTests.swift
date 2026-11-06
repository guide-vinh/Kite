import AppKit
@testable import Kite
import Testing

/// Brief 29B merge fix A: in the real project window at the minimum size, at Medium and Extra Large, with the sidebar
/// shown and hidden, every card of the branch popup and the discard card stays inside the window, whatever shows beside
/// its rows. `Layout.windowMinHeight` is the content under the title-bar row, and SwiftUI keeps the window from getting
/// smaller, so the whole window is that row taller. The footer and the buttons have no AppKit view: the card's frame
/// comes from `PopupCardFrameProbe`, and a
/// card is as tall as its parts, so what is inside the card is on screen.
@MainActor
@Suite(.serialized)
struct BranchPopupMinimumWindowTests {
    @Test(arguments: BranchMinimumWindow.Shot.allCases, [UITextSize.medium, .extraLarge])
    func theCardStaysInsideWithTheSidebarShown(shot: BranchMinimumWindow.Shot, size: UITextSize) async throws {
        try await check(shot, size: size, sidebarShown: true)
    }

    @Test(arguments: BranchMinimumWindow.Shot.allCases, [UITextSize.medium, .extraLarge])
    func theCardStaysInsideWithTheSidebarHidden(shot: BranchMinimumWindow.Shot, size: UITextSize) async throws {
        try await check(shot, size: size, sidebarShown: false)
    }

    /// The error row's sentence is the only way the user learns what to do: all of its lines show, whatever is beside
    /// it. The list used to win the height the row needed; which of them won depended on the order of the layout
    /// passes, so `theErrorRowTakesTheHeightItNeeds` is the test that fails every time.
    @Test(arguments: [BranchMinimumWindow.Shot.loadError, .everything], [UITextSize.medium, .extraLarge])
    func theErrorRowShowsItsWholeSentence(shot: BranchMinimumWindow.Shot, size: UITextSize) async throws {
        let hosted = try #require(await BranchMinimumWindow.make(shot, size: size))
        let shown = try #require(hosted.probe.errorMessage, "the row is up")
        let needed = neededHeight(width: shown.width, size: size)
        #expect(needed > fontSize(size) * Self.oneLineAtMost, "the sentence wraps here, or this proves nothing")
        #expect(shown.height >= needed - Self.tolerance, "\(shot.rawValue) \(size): shown \(shown), needs \(needed)")
        await hosted.close()
    }

    /// Offered less height than its lines, as a list beside it would leave, the row still takes it.
    @Test func theErrorRowTakesTheHeightItNeeds() async throws {
        let probe = PopupCardFrameProbe()
        let size = UITextSize.extraLarge
        let row = BranchPopupErrorRow(message: Self.errorMessage, retry: {})
            .frame(width: Self.narrowRowWidth)
            .frame(height: fontSize(size))
            .environment(\.uiScale, size.scale)
            .environment(\.popupCardFrameProbe, probe)
        let window = SnapshotRenderer.window(with: row, appearance: .aqua, size: Self.rowWindowSize)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let shown = try #require(probe.errorMessage, "the row is up")
        let needed = neededHeight(width: shown.width, size: size)
        #expect(needed > fontSize(size) * Self.oneLineAtMost, "the sentence wraps here, or this proves nothing")
        #expect(shown.height >= needed - Self.tolerance, "shown \(shown), needs \(needed)")
        window.close()
    }

    private func fontSize(_ size: UITextSize) -> CGFloat {
        Typography.branchEmptyMessage.size * size.scale.factor
    }

    /// The height of the sentence at `width`, in the row's font at `size`.
    private func neededHeight(width: CGFloat, size: UITextSize) -> CGFloat {
        (Self.errorMessage as NSString).boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: NSFont.systemFont(ofSize: fontSize(size))]
        ).height
    }

    private func check(_ shot: BranchMinimumWindow.Shot, size: UITextSize, sidebarShown: Bool) async throws {
        let hosted = try #require(await BranchMinimumWindow.make(shot, size: size, sidebarShown: sidebarShown))
        let scale = size.scale
        let window = hosted.bounds
        let card = try #require(hosted.probe.frame, "the card is up")
        let overflow = card.maxY + Layout.findPopupVerticalWindowMargin - window.maxY
        let seen = "\(shot.rawValue) \(size) sidebar \(sidebarShown): window \(window.size) card \(card) "
            + "overflow \(overflow)"
        #expect(overflow <= Self.tolerance, "the card's bottom and the margin stay inside: \(seen)")
        #expect(card.minX >= 0, "\(seen)")
        #expect(card.maxX + scale.length(Layout.branchPopupEdgeMargin) <= window.maxX + Self.tolerance, "\(seen)")
        if shot.isList {
            let field = try #require(hosted.fieldFrame())
            #expect(card.contains(field), "the field is in the card: \(seen) field \(field)")
        }
        if shot.hasScrollingList {
            let rowHeight = scale.length(shot.isList ? Layout.branchPopupRowHeight : Layout.branchConflictRowHeight)
            let list = try #require(hosted.cardList(), "\(seen)")
            #expect(list.frame.height >= rowHeight - Self.tolerance, "a row shows: \(seen) list \(list.frame)")
            #expect(list.content > list.frame.height, "more rows than fit, so it scrolls: \(seen)")
        }
        await hosted.close()
    }

    private static let errorMessage = BranchPopupText.failure(.commandFailed(exitCode: 128), during: .listing)
    private static let narrowRowWidth: CGFloat = 400
    private static let rowWindowSize = NSSize(width: 500, height: 200)
    private static let tolerance: CGFloat = 0.5
    /// One line of text is under this many font sizes tall.
    private static let oneLineAtMost: CGFloat = 1.5
}
