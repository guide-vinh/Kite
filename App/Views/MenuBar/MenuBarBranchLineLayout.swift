import SwiftUI

/// Lays out a menu bar line's main text and the branch after it (step 52) by `MenuBarLineSplit`: the main text first
/// at its own width, the branch in what is left, at most `maxWidth`, hidden below `minWidth`. The branch sits right
/// after the main text (a group header's "project · branch") or at the line's end (`pinsBranchToEnd`, a row's line 2,
/// under the time). The branch subview must take exactly the width it is offered and clip (`MenuBarBranchText`), so a
/// hidden branch draws nothing. Takes the whole width it is offered.
struct MenuBarBranchLineLayout: SwiftUI.Layout {
    let gap: CGFloat
    let minWidth: CGFloat
    let maxWidth: CGFloat
    var pinsBranchToEnd = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let main = subviews.first else {
            return .zero
        }
        let mainIdeal = main.sizeThatFits(.unspecified)
        let branchIdeal = subviews.dropFirst().first?.sizeThatFits(.unspecified) ?? .zero
        let idealWidth = mainIdeal.width + gap + min(branchIdeal.width, maxWidth)
        return CGSize(
            width: proposal.width ?? idealWidth,
            height: max(mainIdeal.height, branchIdeal.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard let main = subviews.first else {
            return
        }
        let branch = subviews.dropFirst().first
        let split = MenuBarLineSplit(
            available: bounds.width,
            mainIdeal: main.sizeThatFits(.unspecified).width,
            branchIdeal: branch?.sizeThatFits(.unspecified).width ?? 0,
            gap: gap, minWidth: minWidth, maxWidth: maxWidth
        )
        main.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: split.main, height: bounds.height)
        )
        let branchX = pinsBranchToEnd ? bounds.maxX - split.branch : bounds.minX + split.main + gap
        branch?.place(
            at: CGPoint(x: branchX, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: split.branch, height: bounds.height)
        )
    }
}
