@testable import Kite
import Testing

/// During a merge or rebase the selected row must not promise that ↩ acts.
struct BranchPopupRowLookTests {
    @Test func normallyTheSelectedRowIsTheFullFill() {
        let look = BranchPopupRowLook(isSelected: true, isCurrent: false, isBlocked: false)
        #expect(look.selection == .focused)
        #expect(look.usesSelectionColors)
        #expect(look.contentOpacity == Layout.fullOpacity)
    }

    @Test func normallyNoRowDims() {
        let look = BranchPopupRowLook(isSelected: false, isCurrent: false, isBlocked: false)
        #expect(look.selection == .none)
        #expect(look.contentOpacity == Layout.fullOpacity)
    }

    @Test func whileBlockedTheCursorIsTheUnfocusedChipWithLabelText() {
        let look = BranchPopupRowLook(isSelected: true, isCurrent: false, isBlocked: true)
        #expect(look.selection == .unfocused)
        #expect(look.selection.fill(isHovered: false, theme: .kiteSky) == .pressedFill)
        #expect(look.selection.edge(theme: .kiteSky, isDark: false) == .panelStroke)
        #expect(look.selection.castsShadow)
        #expect(!look.usesSelectionColors)
    }

    @Test(arguments: [true, false])
    func whileBlockedOtherRowsDim(isSelected: Bool) {
        let look = BranchPopupRowLook(isSelected: isSelected, isCurrent: false, isBlocked: true)
        #expect(look.contentOpacity == Layout.branchBlockedRowOpacity)
        #expect(Layout.branchBlockedRowOpacity == 0.4, "UX2-43: clearly dimmed")
    }

    @Test(arguments: [true, false])
    func whileBlockedTheCurrentRowStaysWhole(isSelected: Bool) {
        let look = BranchPopupRowLook(isSelected: isSelected, isCurrent: true, isBlocked: true)
        #expect(look.contentOpacity == Layout.fullOpacity)
    }

    /// UX2-43: a click on a row cannot switch during a merge, so no row lights up under the pointer.
    @Test(arguments: [true, false])
    func whileBlockedNoRowShowsTheHoverPlate(isCurrent: Bool) {
        #expect(!BranchPopupRowLook(isSelected: false, isCurrent: isCurrent, isBlocked: true).showsHoverPlate)
        #expect(BranchPopupRowLook(isSelected: false, isCurrent: isCurrent, isBlocked: false).showsHoverPlate)
    }
}
