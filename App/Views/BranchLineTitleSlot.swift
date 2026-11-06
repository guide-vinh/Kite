import SwiftUI

/// Holds the branch line's title and changes nothing about its layout. `ViewThatFits` also runs `placeSubviews` on each
/// variant it measures, at the origin, including ones it rejects. Only the variant it chose is placed where the line
/// really is, past the glyph, so that placement alone is what `probe` hears.
struct BranchLineTitleSlot: SwiftUI.Layout {
    let fit: BranchLineFit
    let probe: BranchLineFitProbe?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout Void) -> CGSize {
        subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache _: inout Void
    ) {
        subviews.first?.place(at: bounds.origin, proposal: proposal)
        guard bounds.origin != .zero else {
            return // A measuring pass, not what the screen shows.
        }
        // SwiftUI lays out on the main thread.
        MainActor.assumeIsolated {
            probe?.placed(fit, titleWidth: bounds.width)
        }
    }
}
