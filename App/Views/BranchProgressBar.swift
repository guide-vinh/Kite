import SwiftUI

/// The 4 pt indeterminate bar (git spec §3): an `AccentColor` part sliding along a `TabStripBackground` track; it
/// stands still with Reduce Motion. A pinned `\.motionClock` (a render) holds the part at the clock's phase, as a share
/// of the way along the track.
struct BranchProgressBar: View {
    @State private var isAtEnd = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.motionClock) private var clock

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * Layout.branchProgressBarFraction
            Capsule()
                .fill(palette.tabStripBackground)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(palette.asset(.accentColor))
                        .frame(width: width)
                        .offset(x: (proxy.size.width - width) * position)
                }
                .clipShape(Capsule())
        }
        .frame(height: scale.length(Layout.branchProgressBarHeight))
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion, clock.isLive else { return }
            withAnimation(Motion.branchProgressSlide) {
                isAtEnd = true
            }
        }
    }

    /// How far along the track the part is: its end of the slide on the wall clock, the pinned phase otherwise.
    private var position: Double {
        clock.pinnedPhase ?? (isAtEnd ? 1 : 0)
    }
}
