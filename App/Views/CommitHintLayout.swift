import SwiftUI

/// Offers its one subview at most `maxHeight`, and takes the height the subview chooses: `ViewThatFits` in a stack of
/// unknown height then has a limit to choose by, and the space of what it really shows.
struct CommitHintLayout: SwiftUI.Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
        subviews.first?.sizeThatFits(capped(proposal)) ?? .zero
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache _: inout Void
    ) {
        subviews.first?.place(at: bounds.origin, proposal: capped(proposal))
    }

    private func capped(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width, height: maxHeight)
    }
}
