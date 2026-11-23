import SwiftUI

/// Lays out one view at its own width up to `maxWidth` (step 52, the menu bar row's branch): a short text keeps its
/// width, a long one is offered `maxWidth` and truncates there. Unlike `.frame(maxWidth:)`, which grows to the width it
/// is offered, this hugs its content. Offered less than `minWidth` (a crowded line), it still takes up to `minWidth`.
struct MenuBarCappedWidthLayout: SwiftUI.Layout {
    let minWidth: CGFloat
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let subview = subviews.first else {
            return .zero
        }
        return subview.sizeThatFits(capped(proposal))
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }

    private func capped(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: max(minWidth, min(proposal.width ?? maxWidth, maxWidth)), height: proposal.height)
    }
}
