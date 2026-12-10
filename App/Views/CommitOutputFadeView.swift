import SwiftUI

/// The fade at the bottom of the failure output (brief 29B r3 fix 1): the box's own colour, rising from clear, so the
/// text below reads as cut off and not as finished. It only draws over the text; the text stays as it is.
struct CommitOutputFadeView: View {
    let height: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        LinearGradient(
            colors: [palette.contentBackground.opacity(0), palette.contentBackground],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
