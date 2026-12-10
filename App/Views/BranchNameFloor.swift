import SwiftUI

/// Lays out a truncating name over a hidden floor text: the name never gets narrower than the floor, and the floor is
/// what the pair asks for as its ideal width, so `ViewThatFits` tries the line at the name's minimum. First subview:
/// the floor; last: the name.
struct BranchNameFloor: SwiftUI.Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
        guard let floor = subviews.first, let name = subviews.last else {
            return .zero
        }
        let minimum = floor.sizeThatFits(.unspecified)
        guard let width = proposal.width else {
            return minimum
        }
        let fitted = name.sizeThatFits(ProposedViewSize(width: max(width, minimum.width), height: proposal.height))
        return CGSize(width: max(fitted.width, minimum.width), height: max(fitted.height, minimum.height))
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout Void
    ) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
