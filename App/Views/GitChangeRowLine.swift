import SwiftUI

/// Lays out a Changes row's text and trailing parts by `GitChangeRowFit`: the name and the path from the leading edge,
/// the tag and the actions from the trailing edge. Each subview names its part (`GitChangeRowPart`). A dropped part is
/// placed at no width: it clips itself to nothing and stays in the view tree. `pathFloor` is hidden and only measured.
struct GitChangeRowLine: SwiftUI.Layout {
    let gap: CGFloat
    let trailingGap: CGFloat
    var rowID: GitChangeRowID?
    var probe: GitChangeRowFitProbe?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
        let widths = widths(of: subviews)
        let natural = widths.name + widths.path + widths.tag + widths.actions + gap + trailingGap
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: natural, height: height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout Void
    ) {
        let widths = widths(of: subviews)
        let fit = GitChangeRowFit(available: bounds.width, widths: widths)
        let pathX = bounds.minX + fit.name + gap
        let actionsX = bounds.maxX - fit.actions
        let tagX = actionsX - fit.tag - (fit.actions > 0 ? gap : 0)
        for subview in subviews {
            switch subview[GitChangeRowPart.self] {
            case .name: place(subview, x: bounds.minX, width: fit.name, in: bounds)
            case .path: place(subview, x: pathX, width: fit.path, in: bounds)
            case .pathFloor: place(subview, x: bounds.minX, width: 0, in: bounds)
            case .tag: place(subview, x: tagX, width: fit.tag, in: bounds)
            case .actions: place(subview, x: actionsX, width: fit.actions, in: bounds)
            }
        }
        guard let rowID else {
            return
        }
        // SwiftUI lays out on the main thread.
        MainActor.assumeIsolated {
            probe?.placed(fit, widths: widths, available: bounds.width, row: rowID)
        }
    }

    private func place(_ subview: LayoutSubview, x: CGFloat, width: CGFloat, in bounds: CGRect) {
        subview.place(
            at: CGPoint(x: x, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: width, height: bounds.height)
        )
    }

    private func widths(of subviews: Subviews) -> GitChangeRowFit.Widths {
        var widths = GitChangeRowFit.Widths(name: 0, gap: gap, trailingGap: trailingGap)
        for subview in subviews {
            let width = subview.sizeThatFits(.unspecified).width
            switch subview[GitChangeRowPart.self] {
            case .name: widths.name = width
            case .path: widths.path = width
            case .pathFloor: widths.pathFloor = width
            case .tag: widths.tag = width
            case .actions: widths.actions = width
            }
        }
        return widths
    }
}
