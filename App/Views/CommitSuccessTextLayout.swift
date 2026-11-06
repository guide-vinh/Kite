import SwiftUI

/// Lays out the success text's two parts, the lead and the tail, by `CommitSuccessFit`. A dropped tail is placed 0
/// wide; its view clips itself to that.
struct CommitSuccessTextLayout: SwiftUI.Layout {
    let minimumTail: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
        let (lead, tail) = widths(proposal: proposal, subviews: subviews)
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: lead + tail, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache _: inout Void
    ) {
        let (lead, tail) = widths(proposal: proposal, subviews: subviews)
        var origin = CGPoint(x: bounds.minX, y: bounds.midY)
        for (subview, width) in zip(subviews, [lead, tail]) {
            subview.place(
                at: origin, anchor: .leading, proposal: ProposedViewSize(width: width, height: bounds.height)
            )
            origin.x += width
        }
    }

    private func widths(proposal: ProposedViewSize, subviews: Subviews) -> (lead: CGFloat, tail: CGFloat) {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }
        guard ideal.count == 2 else { return (ideal.first ?? 0, 0) }
        let fit = CommitSuccessFit(lead: ideal[0], tail: ideal[1], minimumTail: minimumTail)
        return (ideal[0], fit.tailWidth(in: proposal.width))
    }
}
