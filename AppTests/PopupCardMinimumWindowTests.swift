import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 31 fix round 1 (F1, F2): in the real project window at the minimum size, at Medium and Extra Large, each list
/// card of the family (Search Everywhere, Go to File, Recent Files) keeps its field and its list inside the window,
/// with room under the list for the footer and the bottom margin (the footer has no AppKit view: `PopupGeometry` and
/// the `popup-min-*` renders show it), and the card narrows to keep `Layout.popupHorizontalWindowMargin` on each side.
@MainActor
struct PopupCardMinimumWindowTests {
    @Test(arguments: PopupCardWindow.Card.allCases, [UITextSize.medium, .extraLarge])
    func fieldAndListStayInsideTheMinimumWindow(card: PopupCardWindow.Card, size: UITextSize) async throws {
        let hosted = try await PopupCardWindow.make(card, textSize: size)
        let window = hosted.window
        let scale = size.scale
        let margin = Layout.popupHorizontalWindowMargin
        let field = try #require(await hosted.field())
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The card's appear animation scales it from 0.98.
        let fieldFrame = field.convert(field.bounds, to: nil)
        #expect(fieldFrame.minY > 0)
        #expect(fieldFrame.maxY < window.frame.height)
        #expect(fieldFrame.minX >= margin)
        #expect(fieldFrame.maxX <= window.frame.width - margin)

        let list = try #require(await hosted.list(under: field), "\(card) \(size): no list under the field")
        let listFrame = list.convert(list.bounds, to: nil)
        let seen = "\(card) \(size): window \(window.frame.size) field \(fieldFrame) list \(listFrame) "
            + "\(type(of: list)) document \(list.documentView.map { "\(type(of: $0))" } ?? "none")"
        #expect(listFrame.maxY <= fieldFrame.minY + 1, "the list sits under the field: \(seen)")
        let underList = Layout.findPopupVerticalWindowMargin + scale.length(Layout.popupFooterHeight)
            + Layout.hairlineWidth
        #expect(listFrame.minY >= underList, "room for the footer and the margin under the list: \(seen)")
        #expect(listFrame.minX >= margin, "\(seen)")
        #expect(listFrame.maxX <= window.frame.width - margin, "\(seen)")
        #expect(listFrame.width <= window.frame.width - 2 * margin, "\(seen)")
        let cardWidth = PopupGeometry.cardWidth(windowWidth: window.frame.width, scale: scale)
        #expect(abs(listFrame.width - cardWidth) <= 1, "card \(cardWidth): \(seen)")
        let contentHeight = try #require(list.documentView).frame.height
        #expect(contentHeight > listFrame.height, "\(card) \(size): more rows than fit, so the list scrolls")
        await hosted.close()
    }

    /// Item 6 of step 37: at the minimum window the bottom of Search Everywhere's list never leaves a section's header
    /// without its first row. The header and the row show together, or the list ends above the header.
    @Test(arguments: [UITextSize.medium, .extraLarge])
    func noSectionHeaderIsLeftWithoutItsFirstRow(size: UITextSize) async throws {
        let hosted = try await PopupCardWindow.make(.se, textSize: size)
        let field = try #require(await hosted.field())
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let list = try #require(await hosted.list(under: field))
        let height = list.convert(list.bounds, to: nil).height
        let scale = size.scale
        let header = scale.length(Layout.searchEverywhereSectionHeaderHeight)
        let row = scale.length(Layout.quickOpenRowHeight)
        var top = scale.length(Layout.popupRowInset)
        for section in hosted.workspace.searchEverywhere.sections {
            let firstRowBottom = top + header + row
            #expect(
                height <= top + 1 || height >= firstRowBottom - 1,
                "\(size): list \(height), \(section.kind) header at \(top), first row ends at \(firstRowBottom)"
            )
            top += header + row * CGFloat(section.items.count)
        }
        await hosted.close()
    }
}
