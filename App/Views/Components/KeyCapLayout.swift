import SwiftUI

/// Sizes a key cap's padded text at its ideal size, but never narrower than tall (width = max(width, height)), and
/// centres it: a one-glyph cap ("⌘", "O", "1") becomes square-ish instead of an upright capsule; wider caps keep their
/// width. Text baselines pass through, so caps still align with text on its first baseline.
struct KeyCapLayout: SwiftUI.Layout {
    func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let content = subviews.first else {
            return .zero
        }
        let size = content.sizeThatFits(.unspecified)
        return CGSize(width: max(size.width, size.height), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified
        )
    }

    func explicitAlignment(
        of guide: VerticalAlignment,
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout ()
    ) -> CGFloat? {
        guard let content = subviews.first else {
            return nil
        }
        let dimensions = content.dimensions(in: .unspecified)
        return (bounds.height - dimensions.height) / 2 + dimensions[guide] // Relative to the bounds' top.
    }
}
