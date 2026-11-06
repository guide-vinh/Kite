import SwiftUI

/// The 4 pt indeterminate bar (git spec §3): an `AccentColor` part sliding along a `TabStripBackground` track; it
/// stands still with Reduce Motion.
struct BranchProgressBar: View {
    @State private var isAtEnd = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * Layout.branchProgressBarFraction
            Capsule()
                .fill(palette.tabStripBackground)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(palette.asset(.accentColor))
                        .frame(width: width)
                        .offset(x: isAtEnd ? proxy.size.width - width : 0)
                }
                .clipShape(Capsule())
        }
        .frame(height: scale.length(Layout.branchProgressBarHeight))
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.branchProgressSlide) {
                isAtEnd = true
            }
        }
    }
}
